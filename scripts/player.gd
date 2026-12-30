extends Node3D
## Birinci şahıs oyuncu. Konumu trene göre tutulur (x, öne uzaklık s),
## böylece tren hızla giderken ve virajlarda titremeden / düşmeden yürünür.

const U = preload("res://scripts/util.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Goods = preload("res://scripts/goods.gd")
const Floors = preload("res://scripts/floors.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Pad = preload("res://scripts/pad.gd")

const TRAY_SIZE := 4
const AMMO := 6             # bir şarjördeki mermi
const START_CLIPS := 1       # güne kaç yedek şarjörle başlanır
const RELOAD_TIME := 1.45     # şarjör sesinin uzunluğu
const AID_TIME := 3.0        # bayılan arkadaşı ayıltma (basılı, sn)
const BAG := 4              # yanında kaç çeşit eşya taşınır (tabanca dahil; şarjörler tabancayla durur)

const EYE := 1.65
const HEAL := 55.0          # ilk yardım çantasının verdiği can
const HEAL_TIME := 2.5
const GROUND := -0.3         # ray kenarının ray üstüne göre yüksekliği
const FIELD_AHEAD := 130.0   # inince lokomotifin önünde ne kadar yürünür (m)
const FIELD_BEHIND := 100.0  # trenin arkasında
const FIELD_IN := 2.0        # ray kenarında trenin gövdesine en çok bu kadar yaklaşılır
const FIELD_OUT := 15.0      # rayın iki yanında
const FIELD_TIGHT := 3.75    # köprüde ve vinç hattının yanında
const LOW_EYE := 0.88        # çömelmişken göz yüksekliği
const CREEP_SPEED := 1.25    # çömelerek yürüme
const TRASH_MAX := 8         # elde en çok kaç çöp taşınır
const PLATFORM := 0.95      # peronun ray üstünden yüksekliği
const SEATED := 1.2         # otururken göz yüksekliği
const BODY := 0.2           # gövde yarı genişliği
const REACH := 2.3
const WALK_SPEED := 2.8
const RUN_SPEED := 4.8
const SENSITIVITY := 0.0025
const FOV := 75.0
const CLOSE_FOV := 42.0

signal message(text: String)

var day                      # day.gd
var train
var orders
var tray: Array[String] = []
var camera: Camera3D
var pos := Vector2(0.3, 8.45)   # x, s (trenin burnundan geriye doğru)
var yaw := 0.62
var pitch := -0.14
var outside := false
var holding_coal := false
var armed := false           # tabanca elde mi
var ammo := AMMO
var lantern := true          # belindeki cılız gaz lambası (L)
# --- İnternetten oynarken ---
var pad := Pad.new()         # tuşlar (kendi klavyen ya da arkadaşından gelen paket)
var remote := false          # oda sahibinin bilgisayarında bir arkadaşın kopyası
var guest := false           # odaya katılmış oyuncunun kendi bilgisayarı
var id := 1                  # ağdaki numarası (oda sahibi 1)
var nick := ""
var forced := 0              # oda sahibi konumu değiştirdi (oturma, raylardan geçme)
var down := false            # baygın: bir arkadaşı ilk yardım yapana kadar kalkamaz
var held := ""               # elde tutulan cep eşyası (1..5; tabanca için "armed")
var reloading := 0.0
var aiding := 0.0            # arkadaşa ilk yardım süresi
var counts := [0, 0, 0]      # çekiç, kürek, ateş: arkadaşta da oynatılsın diye sayılır
var show_hammer := false
var tube_left := 0.0         # eldeki yangın tüpünde kalan sn

var hp := 100.0
var bleeding := false
var moving := false
var healing := 0.0
var pocket := {"civata": 0, "ampul": 0, "parca": 0, "ilkyardim": 0, "tahta": 0, "sarjor": START_CLIPS}
var seat: Dictionary = {}    # oturulan koltuk (boş: ayakta)
var haul_n := {}              # taşınan kolilerde kaçar tane var (yalnız oda sahibinde)
var on_ground := false       # trenden inmiş, ray kenarında
var up := false              # vagonun ikinci katında
var stair := {}              # üstünde olduğu döner merdiven (train.stairs)
var climbing := 0.0          # merdivendeki yeri: 0 alt, 1 üst
var _nag := 0.0              # aynı uyarı üst üste çıkmasın
var _way := 1                # merdivende yüzü yukarı mı (1) aşağı mı (-1)
var bomb := false            # tik tak eden koli elinde
var mop := false              # paspas elinde
var mop_from := -1
var dirty := 0               # elindeki kirli çarşaflar
var clean := 0               # yıkanmış çarşaflar
var _rise := 0.0             # merdivende kalan yükseklik (kamera yumuşak çıksın)
var haul: Array = []         # depodan taşınan koli ya da kömür çuvalı
var tube := false            # yangın tüpü elde mi
var shovel := false          # kabindeki kürek yanında mı
var trash := 0               # toplanan çöpler (depodaki kutuya atılır)
var crouch := false          # C basılı: çömelmiş
var _low := 0.0
var inspecting = null        # evrakına bakılan yolcu
var prompt := ""
var target: Dictionary = {}
var click_blocked := false

var _orbit := Vector2(0.9, 0.22)
var _orbit_distance := 34.0
var _tray_node: Node3D
var _shovel: Node3D
var _shovel_coal: Node3D
var _pistol: Node3D
var _flash: Node3D
var _flash_time := 0.0
var _cooldown := 0.0
var _throw := 0.0
var _bob := 0.0
var _bubble: Label3D
var _bubble_time := 0.0
var _snd_shot: AudioStreamPlayer
var _snd_reload: AudioStreamPlayer
var _tube: Node3D
var _spray: CPUParticles3D
var _snd_spray: AudioStreamPlayer
var _spraying := false
var _lamp: OmniLight3D
var _haul_node: Node3D
var _hammer: Node3D
var _mop: Node3D
var _held_node: Node3D
var _held_shown := ""
var _swing := 0.0
var _slot := 0                # elindekinin gözü (0: 2 tuşu)
var _order: Array = []
var digging := false
var _doing := {}             # basılı tutularak yapılan işler (bırakınca sayaç sıfırlanır)


func setup(the_train) -> void:
	train = the_train
	camera = Camera3D.new()
	camera.near = 0.06
	camera.far = 420.0
	camera.fov = FOV
	add_child(camera)
	camera.current = not remote
	camera.visible = not remote      # eldeki eşyalar yalnız sahibinin ekranında
	_make_shovel()
	_make_pistol()
	_make_tube()
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.4)
	_lamp.light_energy = 0.4
	_lamp.omni_range = 4.0
	_lamp.position = Vector3(-0.3, -0.3, -0.2)
	camera.add_child(_lamp)
	_tray_node = U.node(camera, Vector3(-0.27, -0.26, -0.58))
	_haul_node = U.node(camera, Vector3(0, -0.42, -0.62))
	_held_node = U.node(camera, Vector3(0.2, -0.22, -0.46))
	_make_hammer()
	_mop = U.node(camera, Vector3(0.3, -0.95, -0.75))
	Builder.mop_model(_mop)
	_mop.rotation = Vector3(0.35, 0, 0.12)
	U.bake(_mop, [], false)
	_mop.visible = false
	_snd_shot = Sfx.player(self, Sfx.file("tabanca"), -1.0, "Savas")
	_snd_reload = Sfx.player(self, Sfx.file("sarjor"), -2.0, "Savas")
	_update_camera()


func _make_shovel() -> void:
	_shovel = U.node(camera, Vector3(0.27, -0.3, -0.55))
	U.cyl(_shovel, 0.018, 0.55, Vector3(0.0, -0.075, 0.195), U.mat(Color(0.45, 0.28, 0.14)), Vector3(PI / 2 + 0.27, 0, 0))
	U.box(_shovel, Vector3(0.2, 0.015, 0.22), Vector3(0, 0, -0.18), U.mat(Color(0.4, 0.41, 0.44), 0.4, 0.8))
	_shovel_coal = U.node(_shovel, Vector3(0, 0.035, -0.18))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 14:
		U.box(_shovel_coal, Vector3.ONE * rng.randf_range(0.04, 0.065),
				Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(0.0, 0.04), rng.randf_range(-0.08, 0.08)),
				U.mat(Color(0.025, 0.025, 0.028), 0.55, 0.0), Vector3(rng.randf(), rng.randf(), rng.randf()))
	_shovel.visible = false


func _make_pistol() -> void:
	_pistol = U.node(camera, Vector3(0.17, -0.15, -0.42))
	var steel := U.mat(Color(0.16, 0.17, 0.19), 0.3, 0.85)
	var wood := U.mat(Color(0.36, 0.19, 0.07), 0.5)
	var along := Vector3(PI / 2, 0, 0)
	U.cyl(_pistol, 0.014, 0.17, Vector3(0, 0.012, -0.11), steel, along)
	U.box(_pistol, Vector3(0.008, 0.012, 0.01), Vector3(0, 0.03, -0.19), steel)
	U.cyl(_pistol, 0.028, 0.06, Vector3(0, 0.0, -0.005), steel, along, -1.0, 12)
	U.box(_pistol, Vector3(0.03, 0.045, 0.09), Vector3(0, -0.004, 0.035), steel)
	U.box(_pistol, Vector3(0.032, 0.11, 0.045), Vector3(0, -0.07, 0.075), wood, Vector3(-0.35, 0, 0))
	U.box(_pistol, Vector3(0.008, 0.008, 0.05), Vector3(0, -0.045, 0.025), steel)
	_flash = U.node(_pistol, Vector3(0, 0.012, -0.22))
	var ball := U.sphere(_flash, 0.028, Vector3.ZERO, U.glow(Color(1.0, 0.75, 0.25), 4.0))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.light_energy = 2.0
	light.omni_range = 4.0
	_flash.add_child(light)
	_flash.visible = false
	_pistol.visible = false


func _make_tube() -> void:
	_tube = Builder.tube(camera, Vector3(0.24, -0.52, -0.5))
	_tube.rotation = Vector3(-0.15, 0.2, 0)
	U.bake(_tube, [], false)
	_tube.visible = false
	_spray = train._particles(camera, Vector3(0.12, -0.12, -0.45), 60, 0.55, Color(1, 1, 1, 0.55), 0.07)
	_spray.local_coords = true
	_spray.direction = Vector3(-0.04, 0.03, -1)
	_spray.spread = 9.0
	_spray.gravity = Vector3.ZERO
	_spray.initial_velocity_min = 5.0
	_spray.initial_velocity_max = 7.0
	_snd_spray = Sfx.player(self, Sfx.noise_burst(0.35, 3.0, 0.8, 0.5), -8.0)


func _make_hammer() -> void:
	_hammer = U.node(camera, Vector3(0.24, -0.24, -0.45))
	U.cyl(_hammer, 0.014, 0.34, Vector3(0, 0, 0), U.mat(Color(0.45, 0.28, 0.14)))
	U.box(_hammer, Vector3(0.05, 0.055, 0.15), Vector3(0, 0.17, -0.02), U.mat(Color(0.4, 0.41, 0.44), 0.4, 0.8))
	U.bake(_hammer, [], false)
	_hammer.visible = false


func swing() -> void:
	_swing = 0.28
	counts[0] += 1


## Taşınan yükü değiştirir ve elde gösterir.
func set_haul(load_list: Array) -> void:
	haul = load_list
	for child in _haul_node.get_children():
		child.queue_free()
	if bag_id() > 0:
		var bag := U.node(_haul_node, Vector3(0.12, -0.12, -0.05))
		bag.rotation.y = 0.25
		load("res://scripts/passenger.gd").suitcase(bag, int(str(haul[0]).get_slice("|", 2)))
		return
	if haul.has("komur"):
		var sack := U.node(_haul_node, Vector3(0.0, -0.32, 0.1))
		day.depot.sack_model(sack)
		sack.rotation = Vector3(0.35, 0.4, 0.0)
		U.bake(sack, [], false)
		return
	for i in haul.size():
		var y := i * 0.13
		U.box(_haul_node, Vector3(0.42, 0.12, 0.26), Vector3(0, y, 0), U.mat(Color(0.63, 0.48, 0.3), 1.0))
		U.label(_haul_node, Goods.ITEMS[haul[i]]["name"], Vector3(0, y, 0.135), 0.0011)


## Taşınan emanet valizin numarası (yoksa 0). Yükte "valiz|numara|renk|ad|bilet" diye durur.
func bag_id() -> int:
	return int(str(haul[0]).get_slice("|", 1)) if not haul.is_empty() and str(haul[0]).begins_with("valiz|") else 0


## Peronda mı (ya da kapı eşiğinde mi)?
func on_platform() -> bool:
	return pos.x > 1.3 and pos.y > 9.2 and not on_ground


## Bu eşya kaç göz kaplar? (bir gözde en çok Goods.POCKET kadar durur)
func stacks(id: String) -> int:
	return ceili(pocket[id] / float(Goods.POCKET[id]))


## Taşınan eşyalar, alınış sırasıyla (tabanca hariç: o hep 1. gözde). Aynı eşya birkaç göz kaplayabilir.
func bag() -> Array:
	for id: String in ["ilkyardim", "civata", "parca", "ampul", "tahta"]:
		while _order.count(id) > stacks(id):
			_order.remove_at(_order.rfind(id))
		while _order.count(id) < stacks(id):
			_order.append(id)
	return _order


## O gözde kaç tane var? Önceki gözler dolu sayılır.
func in_slot(index: int) -> int:
	var id: String = bag()[index]
	return mini(int(pocket[id]) - bag().slice(0, index).count(id) * int(Goods.POCKET[id]), Goods.POCKET[id])


## Elindeki eşyanın gözü.
func held_slot() -> int:
	return _slot if _slot < bag().size() and bag()[_slot] == held else bag().find(held)


## Bundan daha kaç tane alınabilir? Önce yarım göz dolar, sonra boş göze geçilir.
func room_for(id: String) -> int:
	var most: int = Goods.POCKET[id]
	if id == "sarjor":
		return most - int(pocket[id])
	var left: int = stacks(id) * most - int(pocket[id])
	return left if left > 0 else (most if bag().size() < BAG - 1 else 0)


## Bu eşya için yer var mı?
func can_carry(id: String) -> bool:
	return id == "sarjor" or room_for(id) > 0


## Eşyanın tuş numarası (yoksa 0).
func slot_key(id: String) -> int:
	var at := bag().find(id)
	return at + 2 if at >= 0 else 0


## 1: tabanca, 2–4: taşınan eşyalar. Aynı tuş yeniden basılınca bırakılır.
func take_slot(index: int) -> void:
	if tube:
		message.emit("Önce yangın tüpünü bırak (Q).")
		return
	if index == 0:
		toggle_pistol()
		return
	if index > bag().size():
		if index < BAG:
			message.emit("Bu göz boş. Depodan ya da peron deposundan eşya al.")
		return
	var what: String = bag()[index - 1]
	if held == what and held_slot() == index - 1:
		held = ""
		return
	armed = false
	held = what
	_slot = index - 1
	click_blocked = not remote
	if what == "ilkyardim":
		message.emit("İlk yardım elinde.  SAĞ TIK basılı: kendine   SOL TIK basılı: arkadaşına / yaralıya")


## Şarjör değiştirir (tabanca eldeyken R, ya da mermi bitince kendiliğinden).
func reload() -> void:
	if reloading > 0.0 or ammo >= AMMO:
		return
	if pocket["sarjor"] <= 0:
		message.emit("Şarjör kalmadı! Depodan ya da peron deposundan al.")
		return
	reloading = RELOAD_TIME
	_snd_reload.play()
	message.emit("Şarjör değişiyor...")


func _update_reload(delta: float) -> void:
	if reloading <= 0.0:
		return
	if not armed:      # silahı indirirse yarım kalır
		reloading = 0.0
		_snd_reload.stop()
		return
	reloading -= delta
	if reloading <= 0.0:
		reloading = 0.0
		pocket["sarjor"] -= 1
		ammo = AMMO


## Yerde yatan oyuncunun gövdesi (ayaktaysa göğsü) dünyada nerede?
func chest() -> Vector3:
	var xf: Transform3D = train.walker_transform(pos.x, pos.y, floor_y()) * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	return xf * (Vector3(0, 0.2, 0.8) if down else Vector3(0, 1.1, 0))


## İlk yardım isteyen arkadaş (baygın, kanayan ya da canı eksik).
func needs_aid() -> bool:
	return down or bleeding or hp < 95.0


func release_click() -> void:
	click_blocked = true


func take_tube() -> void:
	tube = true
	armed = false
	held = ""
	click_blocked = true


func drop_tube() -> void:
	tube = false
	_spraying = false
	day.kitchen.return_tube(self)


func _unhandled_input(event: InputEvent) -> void:
	if remote or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or day.ui_open():
		return
	if event is InputEventMouseMotion:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed and outside:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(2.0)
	elif event is InputEventPanGesture and outside:
		zoom(event.delta.y)   # Mac trackpad


func look(relative: Vector2) -> void:
	if outside:
		_orbit.x = wrapf(_orbit.x - relative.x * SENSITIVITY, -PI, PI)
		_orbit.y = clampf(_orbit.y + relative.y * SENSITIVITY, 0.03, 1.3)
	else:
		yaw = wrapf(yaw - relative.x * SENSITIVITY, -PI, PI)
		pitch = clampf(pitch - relative.y * SENSITIVITY, -1.45, 1.45)


func zoom(amount: float) -> void:
	_orbit_distance = clampf(_orbit_distance + amount, 8.0, 90.0)


## Trenin sağında o noktada peron var mı? (peronun içine inilmez)
func _platform_beside(s: float) -> bool:
	var at: float = train.distance - s
	return train.track.stations.any(func(st):
		var d := wrapf(at - float(st["offset"]), -train.track.length / 2.0, train.track.length / 2.0)
		return d > -train.track.PLATFORM_BACK - 2.0 and d < train.track.PLATFORM_FRONT + 2.0)


## Ray kenarı: trenin iki yanı, önü ve arkası.
func _on_field(p: Vector2) -> bool:
	if train.yard or (p.x > 0.0 and _platform_beside(p.y)):
		return false
	if absf(p.x) - BODY < FIELD_IN - 0.01 and p.y >= -1.9 and p.y <= train.total_length + train.lag + 1.7:
		return false
	var yard: int = day.outpost.ground(train.walker_transform(p.x, p.y, GROUND).origin, BODY) if p.x < 0.0 else 0
	if yard != 0:      # köy, değirmen, karakol
		return yard > 0
	return absf(p.x) + BODY <= (FIELD_TIGHT if _tight(p.y) else FIELD_OUT) and p.y > -FIELD_AHEAD and p.y < train.total_length + FIELD_BEHIND


## Dere ya da vinç hattı: ray kenarı burada dardır.
func _tight(s: float) -> bool:
	var track = train.track
	var at := fposmod(train.distance - s, track.length)
	if track.block_of(at) % track.LEG_BLOCKS == track.BRIDGE_BLOCK and absf(fposmod(at - track.first_block, track.block_length) - track.block_length / 2.0) < 9.0:
		return true
	for i in track.stations.size():
		var d := wrapf(at - float(track.stations[i]["offset"]), -track.length / 2.0, track.length / 2.0)
		if d > -(track.SIDING + 5.0 if i == 0 else track.PLATFORM_BACK) and d < track.PLATFORM_FRONT:
			return true
	return false


func can_stand(p: Vector2) -> bool:
	var body := Rect2(p - Vector2(BODY, BODY), Vector2(BODY, BODY) * 2.0)
	if on_ground:
		return _on_field(p)
	if up:
		var here := Rect2(p - Vector2(BODY, BODY), Vector2(BODY, BODY) * 2.0)
		for door in train.doors:
			if door.has("up") and float(door["amount"]) < 0.6 and (door["rect"] as Rect2).intersects(here):
				return false
		return [Vector2(-BODY, -BODY), Vector2(BODY, -BODY), Vector2(-BODY, BODY), Vector2(BODY, BODY)].all(func(c):
			return train.deck_walk.any(func(r): return r.has_point(p + c)))
	if train.yard and p.x < 1.75 and p.y > 8.0:      # vinç vagonları taşıyor
		return false
	for block in train.blocks:
		if block.intersects(body):
			return false
	if p.x > 5.0:
		for block in train.platform_blocks:
			if block.intersects(body):
				return false
	for door in train.doors:
		if not door.has("up") and float(door["amount"]) < 0.6 and (door["rect"] as Rect2).intersects(body):
			return false
	for corner: Vector2 in [Vector2(-BODY, -BODY), Vector2(BODY, -BODY), Vector2(-BODY, BODY), Vector2(BODY, BODY)]:
		var c := p + corner
		var inside := false
		for i in train.joints.size():      # vagon araları: koptuysa köprü yok
			var r: Rect2 = train.joints[i]["bridge"]
			if c.x >= r.position.x and c.x <= r.end.x and c.y >= r.position.y and c.y <= r.end.y and not train.gap_open(i):
				inside = true
				break
		for r in train.walk:
			if c.x >= r.position.x and c.x <= r.end.x and c.y >= r.position.y and c.y <= r.end.y:
				inside = true
				break
		if not inside:
			for r in train.platform_walk:
				if c.x >= r.position.x and c.x <= r.end.x and c.y >= r.position.y and c.y <= r.end.y:
					inside = true
					break
		if not inside:
			for pair: Array in train.door_walk:
				var r: Rect2 = pair[0]
				if c.x >= r.position.x and c.x <= r.end.x and c.y >= r.position.y and c.y <= r.end.y and (train._side_amount > 0.6 or float(pair[1]["amount"]) > 0.6):
					inside = true
					break
		if not inside:
			return false
	return true


## Duvara çarpınca kayarak ilerler.
func try_move(step: Vector2) -> void:
	if can_stand(Vector2(pos.x + step.x, pos.y)):
		pos.x += step.x
	if can_stand(Vector2(pos.x, pos.y + step.y)):
		pos.y += step.y


## Trenin içinden dışarıdaki noktaya kurşun çıkar mı? Pencere, açık kapı, geçit ve kömür vagonu serbesttir.
func clear_shot(point: Vector3) -> bool:
	if on_ground or outside or on_platform():
		return true
	var where: String = train.place_of(pos.y)
	if where == "gecit" or pos.y < 6.0:
		return true
	var c: Dictionary = {}
	for car: Dictionary in train.cars:
		if pos.y >= float(car["start"]) - 0.2 and pos.y <= float(car["start"]) + float(car["length"]) + 0.2:
			c = car
	if c.is_empty():
		return true
	var inv: Transform3D = (c["node"] as Node3D).global_transform.affine_inverse()
	var a := inv * camera.global_position
	var b := inv * point
	if absf(b.x) < 1.5 or absf(b.x - a.x) < 0.01:
		return where != "vagon"
	var k := (1.46 * signf(b.x) - a.x) / (b.x - a.x)
	var hit := a.lerp(b, k)
	var y := hit.y - Builder.FLOOR
	if where == "tender":
		return y > (1.35 if hit.x > 0.0 else 1.02)
	if absf(hit.z) > float(c["length"]) / 2.0 - 0.1:      # uç duvar
		return false
	for door: Dictionary in train.side_doors:
		if float(door["amount"]) > 0.6 and signf(door["side"]) == signf(hit.x) and absf(float(c["start"]) + float(c["length"]) / 2.0 + hit.z - float(door["s"])) < 0.5 and y > 0.0 and y < 2.1:
			return true
	if up:      # üst katın camları
		return hit.y > Builder.DECK + 0.75 and hit.y < Builder.DECK + 1.55
	return y > 0.88 and y < 2.02


func at_controls() -> bool:
	return outside or (pos.y < float(train.cars[2]["start"]) - 0.3 and not on_platform() and not on_ground)


## Lokomotif kabininin içinde mi? (düdük yalnız buradan çalınır)
func in_cab() -> bool:
	return pos.y > 5.9 and pos.y < 9.45 and not on_platform() and not on_ground


## Önünde bir ekran açık mı (evrak, harita, ampul)?
func busy() -> bool:
	return pad.ui if remote else day.ui_open()


func update(delta: float) -> void:
	if guest:
		_update_guest(delta)
		return
	moving = moving and remote
	var was_busy: bool = busy()
	crouch = not down and not was_busy and not outside and seat.is_empty() and pad.pressed("crouch")
	if down:
		pad.begin()
	elif remote:
		pad.begin()
		if not seat.is_empty() and pos != seat["pos"]:
			seat = {}
		if inspecting != null and not is_instance_valid(inspecting):
			inspecting = null
	elif inspecting != null:
		_handle_inspection()
	elif was_busy:
		_handle_overlay()
	else:
		_walk(delta)
	_update_camera()
	_find_target()
	# Evrakın kapatıldığı karede aynı tuş yeniden açmasın
	if not busy() and not was_busy and not down:
		_handle_controls(delta)
		_update_reload(delta)
	if held != "" and pocket[held] <= 0:      # sonuncusu kullanıldı
		held = ""
	_update_prompt()
	var kind: String = target.get("kind", "")
	show_hammer = not armed and not tube and haul.is_empty() and not holding_coal \
			and (kind in ["joint", "window"] or (kind == "clear" and not day.roads.needs_shovel()) or (kind == "bolt" and pocket["civata"] > 0) or held in ["civata", "tahta"])
	_update_hands(delta)


## Eldeki eşyalar ve kısa hareketler.
func _update_hands(delta: float) -> void:
	if guest and reloading > 0.0:
		reloading = maxf(reloading - delta, 0.01)
	_throw = maxf(_throw - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	_swing = maxf(_swing - delta, 0.0)
	_flash_time -= delta
	if not remote:
		var free_hands: bool = not outside and not busy() and not down
		if _held_shown != held:
			_held_shown = held
			for child in _held_node.get_children():
				child.queue_free()
			if held != "":
				var model := Goods.make(_held_node, held, Vector3.ZERO)
				model.rotation.y = -0.5 if held != "ilkyardim" else 1.2
				model.scale = Vector3.ONE * (0.9 if held != "civata" else 0.7)
		_held_node.visible = free_hands and held != ""
		_held_node.position = Vector3(0.2, -0.24, -0.46)
		if healing > 0.0 or aiding > 0.0:      # sararken elde oynar
			_held_node.position += Vector3(-0.1, 0.05 + 0.02 * sin(Time.get_ticks_msec() * 0.012), 0.0)
		elif held in ["civata", "tahta"]:
			_held_node.position = Vector3(-0.16, -0.24, -0.46)
		_haul_node.visible = free_hands and not haul.is_empty() and not armed and held == ""
		_hammer.visible = free_hands and (show_hammer or _swing > 0.0)
		_hammer.rotation.x = -0.5 - 1.1 * sin(PI * _swing / 0.28)
		_pistol.visible = free_hands and armed
		_tube.visible = free_hands and tube
		_spray.emitting = _spraying and free_hands
		_shovel.visible = free_hands and shovel_ready()
		_mop.visible = free_hands and mop and not armed and not tube and held == "" and haul.is_empty() and tray.is_empty()
		_tray_node.visible = free_hands and not tube and haul.is_empty() and held == "" and not _hammer.visible and not tray.is_empty()
		_shovel_coal.visible = holding_coal
		_shovel.position = Vector3(0.27, -0.3, -0.55 - 0.4 * sin(PI * _throw / 0.35))
		_shovel.rotation.x = -0.5 * sin(PI * _throw / 0.35) if digging else 0.0
		var kick := maxf(_cooldown - 0.2, 0.0)
		_pistol.position = Vector3(0.17, -0.15 + kick * 0.12, -0.42 + kick * 0.3)
		_pistol.rotation.x = kick * 1.2 - (0.9 * sin(PI * clampf(reloading / RELOAD_TIME, 0.0, 1.0)))
		_flash.visible = _flash_time > 0.0

	if _bubble != null:
		_bubble_time -= delta
		if _bubble_time <= 0.0 or not is_instance_valid(_bubble):
			if is_instance_valid(_bubble):
				_bubble.queue_free()
			_bubble = null


# ---------------------------------------------------------------- odaya katılmış oyuncu

## Yürüme ve bakış bu bilgisayarda; E, kollar, ateş gibi her iş oda sahibine gider.
func _update_guest(delta: float) -> void:
	moving = false
	crouch = not down and not day.ui_open() and not outside and seat.is_empty() and Input.is_action_pressed("crouch")
	if down:
		pass
	elif inspecting != null:
		_handle_inspection()
	elif day.ui_open():
		_handle_overlay()
	else:
		_walk(delta)
		if Input.is_action_just_pressed("view"):
			outside = not outside
		if Input.is_action_just_pressed("lantern"):
			lantern = not lantern
			_lamp.visible = lantern
		if Input.is_action_just_pressed("posters"):
			day.hud.toggle_posters(day)
		if Input.is_action_just_pressed("case"):
			day.case_ui.open()
	_update_camera()
	_update_hands(delta)


## Oda sahibine: neredeyim, nereye bakıyorum, hangi tuşlar basılı.
func guest_packet(taps: int) -> Array:
	var held := 0
	var ui: bool = day.ui_open() or day.screens.is_open
	var playing := not ui and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not click_blocked
	for i in Pad.KEYS.size():
		var key: String = Pad.KEYS[i]
		if (playing or (not ui and not key in ["primary", "secondary"])) and Input.is_action_pressed(key):
			held |= 1 << i
	return [forced, pos, snappedf(yaw, 0.001), snappedf(pitch, 0.001), moving, outside, ui, held, taps, up, train.stairs.find(stair) if not stair.is_empty() else -1, snappedf(climbing, 0.01)]


## Bu karede basılan tuşlar (paket gönderilene kadar biriktirilir).
func guest_taps() -> int:
	if click_blocked and not Input.is_action_pressed("primary"):
		click_blocked = false
	if day.ui_open() or day.screens.is_open:
		return 0
	var mouse := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not click_blocked
	var taps := 0
	for i in Pad.KEYS.size():
		var key: String = Pad.KEYS[i]
		if Input.is_action_just_pressed(key) and (mouse or not key in ["primary", "secondary"]):
			taps |= 1 << i
	return taps


## Oda sahibinde: arkadaşın paketini uygular.
func take_packet(p: Array) -> void:
	if p[0] == forced and not down:      # konumu biz değiştirdiysek yenisini beklemeden alma
		var to: Vector2 = p[1]
		if to.is_finite():
			pos = to
			up = bool(p[9])
			var step := int(p[10])
			stair = train.stairs[step] if step >= 0 and step < train.stairs.size() else {}
			climbing = clampf(float(p[11]), -1.0, 2.0)
	yaw = p[2]
	pitch = p[3]
	moving = p[4]
	outside = p[5]
	pad.ui = p[6]
	pad.feed(p[7], p[8])


## Oda sahibinden arkadaşa: elinde ne var, canı kaç, nereye oturdu.
func net_state() -> Dictionary:
	return {"held": held, "reload": reloading > 0.0, "heal": healing > 0.0, "aid": aiding > 0.0, "armed": armed, "mop": mop, "tube": tube, "tray": tray.duplicate(), "haul": haul.duplicate(), "coal": holding_coal,
			"hammer": show_hammer, "shovel": shovel, "dig": digging, "spray": _spraying, "counts": counts.duplicate(), "down": down,
			"ground": on_ground, "up": up, "forced": forced, "pos": pos if forced > 0 else Vector2.ZERO, "yaw": yaw if forced > 0 else 0.0,
			"seat": {} if seat.is_empty() else {"pos": seat["pos"], "stand": seat["stand"], "yaw": seat["yaw"], "lift": seat.get("lift", 0.0), "pitch": seat.get("pitch", -0.12 if seat["yaw"] == 0.0 else -0.5)}}


func net_apply(state: Dictionary) -> void:
	armed = state["armed"]
	tube = state["tube"]
	mop = state["mop"]
	if tray != state["tray"]:
		tray.assign(state["tray"])
		_refresh_tray()
	if haul != state["haul"]:
		set_haul(state["haul"].duplicate())
	holding_coal = state["coal"]
	show_hammer = state["hammer"]
	shovel = state["shovel"]
	digging = state["dig"]
	_spraying = state["spray"]
	down = state["down"]
	on_ground = state["ground"]
	held = state["held"]
	healing = 1.0 if state["heal"] else 0.0
	aiding = 1.0 if state["aid"] else 0.0
	if state["reload"] and reloading <= 0.0:
		reloading = RELOAD_TIME
	elif not state["reload"]:
		reloading = 0.0
	var now: Array = state["counts"]
	if now[0] != counts[0]:
		_swing = 0.28
	if now[1] != counts[1]:
		_throw = 0.35
	if now[2] != counts[2]:
		_cooldown = 0.4
		_flash_time = 0.06
	counts = now
	if state["forced"] != forced:
		forced = state["forced"]
		up = state["up"]      # kendi çıkıp inmesini arkadaş kendisi bildirir
		stair = {}
		pos = state["pos"]
		seat = state["seat"]
		if not seat.is_empty():
			pitch = seat["pitch"]
		yaw = seat["yaw"] if not seat.is_empty() else state["yaw"]


## Zeminin (x, s) noktasındaki yüksekliği: peron vagondan biraz alçaktır.
static func ground_at(p: Vector2) -> float:
	if p.x < -1.9:
		return GROUND
	return lerpf(Builder.FLOOR, PLATFORM, clampf((p.x - 1.4) / 0.5, 0.0, 1.0)) if p.y > 9.2 else Builder.FLOOR


## Bastığı yerin ray üstüne göre yüksekliği.
func floor_y() -> float:
	if day != null and day.hotel != null and day.hotel.elevator.rides(self):
		return day.hotel.elevator.height()
	if not stair.is_empty():
		return Floors.stair_at(stair, climbing).y
	return GROUND if on_ground else (Builder.DECK if up else ground_at(pos))


## Kürek elde ve kullanıma hazır mı?
func shovel_ready() -> bool:
	return shovel and not mop and not armed and not tube and held == "" and haul.is_empty() and tray.is_empty()


## Arkadaşların ekranında bu oyuncu: [x, s, bakış, yürüyor, oturuyor, baygın, elinde, zemin, çömelmiş]
func mate_state() -> Array:
	var what := "silah" if armed else (("yardim" if held == "ilkyardim" else "") if held != "" else ("tup" if tube else ("komur" if haul.has("komur") else ("valiz" if bag_id() > 0 else ("koli" if not haul.is_empty() else ("tepsi" if not tray.is_empty() else ("paspas" if mop else "")))))))
	return [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(yaw, 0.02), moving, not seat.is_empty(), down, what, floor_y(), crouch]


func _walk(delta: float) -> void:
	if outside:
		return
	if train.split >= 0 and train.gap_open(train.split):      # köprüdeyken koptuysa sağlam zemine çekil
		var joint: Dictionary = train.joints[train.split]
		if pos.y > float(joint["from"]) + 0.6 and pos.y < float(joint["to"]) - 0.6:
			pos.y = float(joint["from"]) + 0.5 if pos.y < (float(joint["from"]) + float(joint["to"])) / 2.0 else float(joint["to"]) - 0.5
			pos.x = clampf(pos.x, -0.3, 0.3)
	_nag = maxf(_nag - delta, 0.0)
	if day.hotel.elevator.carry(self, delta):      # asansörün içinde
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if not stair.is_empty():
		_walk_stair(input, delta)
		return
	if not seat.is_empty() and pos != seat["pos"]:
		seat = {}
	if input == Vector2.ZERO:
		return
	if seat.is_empty() and pos.x > 0.9 and not on_ground and not can_stand(pos):      # peron ya da eşik kapandıysa donup kalmasın
		for i in 60:
			if can_stand(Vector2(pos.x - i * 0.1, pos.y)):
				pos.x -= i * 0.1
				break
	if not seat.is_empty():      # yürümeye kalkınca kalkar
		stand_up()
	moving = true
	var speed := CREEP_SPEED if crouch else (RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED)
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	if _start_stair(Vector2(dir.x, dir.z)):
		return
	try_move(Vector2(dir.x, dir.z) * speed * delta)
	_bob += delta * speed * 3.2


## Döner merdivenin başındaysa ve ona doğru yürüyorsa basamağa adım atar.
func _start_stair(dir: Vector2) -> bool:
	if on_ground or on_platform():
		return false
	for st: Dictionary in train.stairs:
		if not train.has(st["needs"]) or absf(pos.y - float(st["s"])) > 0.42:
			continue
		var from: float = st["high"] if up else st["low"]
		if absf(pos.x - from) > 0.4 or dir.x > -0.55:
			continue
		if st["hotel"] and not tray.is_empty():
			if _nag <= 0.0:
				_nag = 3.0
				message.emit("Otelin merdiveninde tepsi taşınmaz: asansöre bin." if not up else "Tepsiyle inilmez: asansöre bin ya da bırak (Q).")
			return false
		if not haul.is_empty() or tube:
			if _nag <= 0.0:
				_nag = 3.0
				message.emit("Elin doluyken merdivene çıkılmaz. Önce bırak (Q).")
			return false
		stair = st
		climbing = 1.0 + Floors.EDGE if up else -Floors.EDGE
		_way = -1 if up else 1
		return true
	return false


## W ilerler, S geri gider; bakış basamakların kıvrımını izler.
func _walk_stair(input: Vector2, delta: float) -> void:
	if input == Vector2.ZERO:
		return
	var ahead := 0.02
	var t := clampf(climbing, 0.0, 1.0)
	var a: Vector3 = Floors.stair_at(stair, clampf(t, 0.0, 1.0 - ahead))
	var b: Vector3 = Floors.stair_at(stair, clampf(t, 0.0, 1.0 - ahead) + ahead)
	var along := atan2(-(b.x - a.x), -(b.z - a.z))      # yukarı çıkan yön
	var off := absf(wrapf(yaw - along, -PI, PI))
	if climbing > 0.12 and climbing < 0.88:
		_way = 1 if off < 1.1 else (-1 if off > PI - 1.1 else _way)
	var push := -input.y if absf(input.y) > 0.2 else 0.0
	if push == 0.0:
		return
	moving = true
	var speed := 1.5 if crouch else (3.4 if Input.is_action_pressed("run") else 2.2)
	climbing += push * _way * speed * delta / 3.4
	yaw = lerp_angle(yaw, along if _way > 0 else along + PI, 1.0 - exp(-delta * 5.0))
	_bob += delta * speed * 3.2
	var at: Vector3 = Floors.stair_at(stair, climbing)
	pos = Vector2(at.x, float(stair["s"]) + at.z - float((stair["at"] as Vector2).y))
	up = climbing > 0.5
	if climbing <= -Floors.EDGE or climbing >= 1.0 + Floors.EDGE:
		up = climbing > 0.5
		pos = Vector2(stair["high"] if up else stair["low"], stair["s"])
		stair = {}


func sit(place: Dictionary) -> void:
	if day != null and day.players.any(func(p): return p != self and not p.seat.is_empty() and p.seat["pos"] == place["pos"]):
		message.emit("Orada arkadaşın oturuyor.")
		return
	seat = place
	forced += 1
	pos = place["pos"]
	yaw = place["yaw"]
	pitch = place.get("pitch", -0.12 if yaw == 0.0 else -0.5)


func stand_up() -> void:
	pos = seat["stand"]
	seat = {}


## Kopan vagonla lokomotif arasını raylardan yürüyerek geçer.
func cross_gap() -> void:
	if absf(train.speed) > 0.2 or absf(train.tail_speed) > 0.2:
		message.emit("Önce iki taraf da dursun.")
		return
	var joint: Dictionary = train.joints[train.split]
	var to_front: bool = pos.y > (float(joint["from"]) + float(joint["to"])) / 2.0
	pos = Vector2(0.0, float(joint["from"]) + 0.45 if to_front else float(joint["to"]) - 0.45)
	yaw = 0.0 if to_front else PI
	day.time_left -= minf(train.lag / 3.0, 30.0)
	forced += 1
	day.fx("blackout", self)
	message.emit("Raylardan yürüyüp %s geçtin." % ("öne" if to_front else "arkadaki vagonlara"))


func _update_camera() -> void:
	if inspecting != null and is_instance_valid(inspecting) and not remote:
		# Yakın plan: yolcunun yüzü karşıdan
		var head: Vector3 = inspecting.head.global_position
		var front: Vector3 = -inspecting.global_basis.z
		camera.look_at_from_position(head + front * 1.0 + Vector3(0, 0.0, 0), head + Vector3(0, -0.095, 0), Vector3.UP)
		camera.fov = CLOSE_FOV
		return
	camera.fov = FOV
	if outside and not remote:
		var mid: Transform3D = train.walker_transform(0.0, train.total_length / 2.0, 2.0)
		var offset := Basis.from_euler(Vector3(-_orbit.y, _orbit.x, 0)) * Vector3(0, 0, _orbit_distance)
		var from := mid.origin + mid.basis * offset
		from.y = maxf(from.y, 0.8)
		camera.look_at_from_position(from, mid.origin, Vector3.UP)
		return
	var bob := sin(_bob) * 0.025
	_rise = move_toward(_rise, 0.0, get_process_delta_time() * 3.4)
	var ground := floor_y() + _rise
	_low = move_toward(_low, 1.0 if crouch else 0.0, get_process_delta_time() * 5.0)
	var jolt: float = train.shake * train.shake_force * 0.05
	if jolt > 0.0:
		bob += randf_range(-jolt, jolt)
	var xf: Transform3D = train.walker_transform(pos.x + randf_range(-jolt, jolt), pos.y, ground + (0.45 if down else (lerpf(EYE, LOW_EYE, smoothstep(0.0, 1.0, _low)) if seat.is_empty() else SEATED + float(seat.get("lift", 0.0)))) + bob)
	camera.global_transform = xf * Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), Vector3.ZERO)


func begin_inspect(person) -> void:
	inspecting = person
	_update_camera()


func end_inspect() -> void:
	inspecting = null
	click_blocked = true
	_update_camera()


func _handle_inspection() -> void:
	if not is_instance_valid(inspecting):
		day.inspect.close()
	elif Input.is_action_just_pressed("approve"):
		day.decide(true)
	elif Input.is_action_just_pressed("reject"):
		day.decide(false)
	elif Input.is_action_just_pressed("posters"):
		day.hud.toggle_posters(day)
	elif Input.is_action_just_pressed("ask1"):
		day.inspect.ask(0)
	elif Input.is_action_just_pressed("ask2"):
		day.inspect.ask(1)
	elif Input.is_action_just_pressed("ask3"):
		day.inspect.ask(2)
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		day.inspect.close()


## Harita ya da ampul ekranı açıkken tuşlar.
func _handle_overlay() -> void:
	var leave := Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel")
	if day.map_ui.is_open:
		if Input.is_action_just_pressed("approve"):
			day.map_ui.press(0)
		elif Input.is_action_just_pressed("reject"):
			day.map_ui.press(1)
		elif Input.is_action_just_pressed("ask1") and day.roads.calling:
			day.map_ui._answer()
		elif leave:
			day.map_ui.close()
	elif day.shop_ui.is_open or day.bar_ui.is_open:
		if leave:
			day.shop_ui.close()
			day.bar_ui.close()
	elif day.mic_ui.is_open:
		for i in 3:
			if Input.is_action_just_pressed("slot%d" % (i + 1)):
				day.mic_ui.pick(i)
				return
		if leave:
			day.mic_ui.close()
	elif day.case_ui.is_open and (leave or Input.is_action_just_pressed("case")):
		day.case_ui.close()
	elif day.check_ui.is_open:
		if Input.is_action_just_pressed("slot1"):
			day.check_ui.decide(-2)
		elif Input.is_action_just_pressed("slot2"):
			day.check_ui.accuse()
		elif leave:
			day.check_ui.close()
	elif day.story_ui.is_open:
		for i in 3:
			if Input.is_action_just_pressed("slot%d" % (i + 1)):
				day.story_ui.pick(i)
				return
		if leave:      # cevapsız kapatmak
			day.story_ui.close()
			day._do_or_send("story", -1)
	elif leave:
		day.clue_ui.close()
		day.freight_ui.close()
		day.log_ui.close()
		day.repair_ui.close()
		day.bag_ui.close()
		day.bulb_ui.close()


## Şu an anlamı olmayan şeyler seçilmez.
func _ignored(it: Dictionary) -> bool:
	if it.has("platform") != on_platform() or it.has("ground") != on_ground or (it.has("deck") if it["kind"] != "passenger" else it["person"].high()) != up or (not stair.is_empty() and it["kind"] != "passenger"):
		return true
	if (it.has("needs") and not train.has(it["needs"])) or (it.has("without") and train.has(it["without"])):
		return true
	match it["kind"]:
		"item", "supply":
			return train.cap(it["item"]) == 0
		"fuse":
			return not train.fuses.has(it["fuse"])
		"sack":
			return int(day.depot.sacks[it["station"]]) >> int(it["n"]) & 1 == 0
		"clear":
			return not (day.roads.can_clear() if it.has("ground") else day.roads.blocked)
		"outdoor":      # duraktayken biniş kapıları zaten açıktır; kalkışta perona bakanlar elle açılır
			return not (day.phase in ["driving", "leaving"] or train.side_doors[it["side"]]["side"] < 0.0)      # soldan her zaman inilir
		"stepoff":
			return (day.phase != "driving" and train.side_doors[it["side"]]["side"] > 0.0) or not train.side_doors[it["side"]]["open"]
		"wc":
			return float(it["door"]["amount"]) < 0.5 and (pos.x > 0.6 if up else pos.x < 0.55)
		"staff":
			return not day.staff.can_hire(it["job"])
		"shovel":
			return not shovel and train.shovels <= 0
		"tray":
			return not train.trays.has(it["tray"])
		"bolt":
			return not train.bolts[it["index"]]["out"]
		"fix":
			return not train.broken[it["what"]]
		"joint":
			return int(it["joint"]) < 0 or train.joints[it["joint"]]["bolts"][it["bolt"]]["state"] == 0
		"window":
			return train.panes[it["index"]]["state"] != 1
		"cross":
			return int(it["joint"]) < 0 or not train.gap_open(it["joint"]) or train.hanging(it["joint"]) or it["front"] != (pos.y < float(train.joints[it["joint"]]["from"]) + 1.2)
		"seat":
			return not seat.is_empty()
	return false


func _find_target() -> void:
	target = {}
	if day.hotel.elevator.rides(self):      # yalnız kabindeki düğmeler
		target = {"kind": "liftcab"}
		return
	if outside or busy() or down:
		return
	var origin := camera.global_position
	var dir := -camera.global_basis.z
	var best := INF
	for it in train.interactables:
		var node: Node3D = it["node"]
		var p := node.global_position
		var t := (p - origin).dot(dir)
		if t < 0.1 or t > (float(it["far"]) if armed and it.has("far") else REACH):
			continue
		var miss := (origin + dir * t).distance_to(p)
		if miss > float(it["radius"]) or _ignored(it) or (not it.has("platform") and not it.has("ground") and _behind_closed_door(it, p)):
			continue
		var score := miss / float(it["radius"]) + t * 0.2
		if score < best:
			best = score
			target = it
	# Baygın ya da yaralı arkadaş
	for p in day.players:
		if p == self or p.up != up or not (p.down or (held == "ilkyardim" and p.needs_aid())):
			continue
		var at: Vector3 = p.chest()
		var t := (at - origin).dot(dir)
		if t < 0.1 or t > REACH + 0.4 or (origin + dir * t).distance_to(at) > 0.75:
			continue
		target = {"kind": "friend", "friend": p}


## Kapalı bir kapının arkasındaki şeyler seçilemez.
func _behind_closed_door(it: Dictionary, point: Vector3) -> bool:
	var group: String = it["door"]["group"] if it.get("kind", "") == "door" else ""
	return blocked_by_door(point, group)


func blocked_by_door(point: Vector3, except_group: String = "") -> bool:
	var s: float = train.s_of(point)
	for door in train.doors:
		if door.has("wc") or up or float(door["amount"]) > 0.5 or door["group"] == except_group:
			continue
		if (pos.y - float(door["s"])) * (s - float(door["s"])) < 0.0:
			return true
	return false


func _use_door(door: Dictionary) -> void:
	if door["open"]:
		var body := Rect2(pos - Vector2(BODY, BODY), Vector2(BODY, BODY) * 2.0)
		for other in train.doors:
			if other["group"] == door["group"] and (other["rect"] as Rect2).intersects(body):
				message.emit("Önce kapının önünden çekil.")
				return
	train.set_door_group(door["group"], not door["open"])


## id: raftaki mal. Eller doluysa koliler rafa yerleşir, boşsa mal alınır.
func _take_item(id: String) -> void:
	if not haul.is_empty():
		_store_haul(Goods.home(id))
		return
	var name: String = Goods.ITEMS[id]["name"]
	if train.count[id] <= 0:
		message.emit("%s bitti! Durakta ikmal yap." % name if not (id in Goods.COLD and train.fridge_heat >= 0.99) else "Hepsi bozulmuş! Buzdolabı elektriksiz kaldı.")
		return
	if Goods.POCKET.has(id):
		if not can_carry(id):
			message.emit("Üstünde yer yok: tabanca dahil %d gözün var. Birini eline alıp Q ile bırak." % BAG)
			return
		var room := room_for(id)
		if room <= 0:
			message.emit("Cebinde yeterince var: %d %s." % [pocket[id], Goods.ITEMS[id]["low"]])
			return
		var got: int = train.take_stock(id, room)
		pocket[id] += got
		message.emit("%d %s aldın, üstünde %d tane var." % [got, Goods.ITEMS[id]["low"], pocket[id]])
		return
	if tray.size() >= TRAY_SIZE:
		message.emit("Tepsi dolu. Teslim et ya da Q ile bırak.")
		return
	train.take_stock(id)
	tray.append(id)
	_refresh_tray()
	if id.begins_with("ham_"):
		message.emit("%s alındı. Personel vagonunda pişir." % name)


## Taşınan kolileri rafa boşaltır. where: "depo", "dolap" (personel vagonu) ya da "bar"
func _store_haul(where: String) -> void:
	if bag_id() > 0:
		message.emit("Bu valiz otelin: resepsiyondaki dolabına koy.")
		return
	if haul.has("komur"):
		message.emit("Kömür çuvalı kömür vagonuna gider.")
		return
	var names := PackedStringArray()
	var rest: Array = haul.filter(func(id): return Goods.home(id) != where)
	var keep_n := {}
	for id: String in rest:
		keep_n[id] = haul_n.get(id, 0)
	if rest.size() == haul.size():
		message.emit("Bu koli %s gider." % Goods.HOME_NAME[Goods.home(rest[0])])
		return
	for id: String in haul.filter(func(id): return not id in rest):
		train.add_stock(id, int(haul_n.get(id, 0)))
		names.append("%d %s" % [haul_n.get(id, 0), Goods.ITEMS[id]["low"]])
	haul_n = keep_n
	set_haul(rest)
	message.emit("Yerleşti: " + ", ".join(names) + ("" if rest.is_empty() else ".  Kalanı %s koy." % Goods.HOME_NAME[Goods.home(rest[0])]))


## Hizmet dolabından paspası alır ya da geri koyar.
func use_closet(index: int) -> void:
	if mop:
		put_mop()
		message.emit("Paspas dolaba kondu.")
	elif train.closets[index]["taken"]:
		message.emit("Bu dolabın paspası alınmış.")
	elif not haul.is_empty() or tube:
		message.emit("Önce elindekini bırak (Q).")
	else:
		mop = true
		mop_from = index
		armed = false
		held = ""
		train.closets[index]["taken"] = true
		train.show_mops()
		message.emit("Paspas elinde. Yerdeki kirlere ve pis tuvaletlere bak, E.")


func put_mop() -> void:
	if mop and mop_from >= 0:
		train.closets[mop_from]["taken"] = false
		train.show_mops()
	mop = false
	mop_from = -1


func drop_item() -> void:
	if day.water.drop_by(self):
		message.emit("Hortum yere bırakıldı.")
		return
	if bomb:
		day.stories.throw_bomb(self)
		return
	if held != "":      # eldeki eşya depoya döner, yeri açılır
		message.emit("%s bırakıldı, depoya döndü." % Goods.ITEMS[held]["name"])
		var n := in_slot(held_slot())
		train.add_stock(held, n)
		pocket[held] -= n
		held = ""
		return
	if bag_id() > 0:
		day.hotel.drop(self)
		return
	if not haul.is_empty():
		var back := 1 if haul.has("komur") else 0      # parası kasaya döner
		if back > 0 and day.phase != "driving":
			day.depot.return_sack()
		for id: String in haul_n:
			back += int(haul_n[id]) * int(Goods.COST[id])
		haul_n = {}
		set_haul([])
		if back > 0:
			day.pay_cash(-back, "İade")
		message.emit("Yük bırakıldı, %d kr kasaya döndü." % back)
		return
	if not tray.is_empty():
		var id: String = tray.pop_back()
		_refresh_tray()
		if train.count.has(id):
			train.add_stock(id, 1)
			message.emit("%s depoya geri kondu." % Goods.ITEMS[id]["name"])
		else:
			message.emit("%s bırakıldı." % Goods.ITEMS[id]["name"])
		return
	if mop:
		put_mop()
		message.emit("Paspas dolabına kondu.")
		return
	if shovel:
		hang_shovel()


func hang_shovel() -> void:
	if holding_coal:
		holding_coal = false
		train.tender = minf(train.tender + train.SHOVEL, train.tender_cap())
	shovel = false
	train.shovels += 1
	train.show_shovels()
	message.emit("Kürek yerine asıldı.")


func take_shovel() -> void:
	shovel = true
	armed = false
	held = ""
	train.shovels -= 1
	train.show_shovels()
	message.emit("Kürek sende. Kömür atmak ve yolu temizlemek için.")


## Depo vagonundaki büyük kutuya boşaltır.
func empty_trash() -> void:
	if trash <= 0:
		message.emit("Elinde çöp yok. Yolcuların önündeki tepsilerden topla.")
		return
	day.dump_trash(trash)
	message.emit("%d çöp atıldı.   Temizlik: %d/100" % [trash, roundi(day.hygiene)])
	trash = 0


## Koltuk tepsisi: siparişi koy ya da çöpü topla.
func _use_tray(index: int) -> void:
	if train.trays[index][0] == "trash":
		if trash >= TRASH_MAX:
			message.emit("Ellerin dolu, önce depodaki çöp kutusuna at.")
			return
		trash += 1
		train.set_tray(index, "")
		return
	var person = train.seats[index]["person"]
	if person == null or person.order.is_empty() or person.order.get("dark", false):
		return
	if tray.has(person.order["item"]):
		_deliver(person)
	else:
		message.emit("%s bekliyor, tepsinde yok." % Goods.ITEMS[person.order["item"]]["name"])


func _deliver(person) -> void:
	var id: String = person.order["item"]
	tray.erase(id)
	_refresh_tray()
	if not orders.lit(person):      # karanlıkta yiyemez: ışık gelince yer, o zaman öder
		orders.leave_dark(person.order)
		_say(person, "Karanlıkta göremiyorum ki!")
		message.emit("Vagonda elektrik yok. %s önünde duruyor; ışık gelince yiyip ödeyecek." % Goods.ITEMS[id]["name"])
		return
	var pay: Array = orders.deliver(person.order)
	day.pay_cash(-pay[0], Goods.ITEMS[id]["name"] + " satışı")
	_say(person, "Teşekkür ederim!")
	message.emit("%s: kasaya +%d kr%s" % [Goods.ITEMS[id]["name"], pay[0], "   VIP bahşişi: sana +%d kr" % pay[1] if pay[1] > 0 else ""])


func _refresh_tray() -> void:
	for child in _tray_node.get_children():
		child.queue_free()
	if tray.is_empty():
		return
	U.box(_tray_node, Vector3(0.4, 0.012, 0.22), Vector3.ZERO, U.mat(Color(0.75, 0.76, 0.8), 0.3, 0.8))
	for z: float in [-0.11, 0.11]:
		U.box(_tray_node, Vector3(0.4, 0.02, 0.008), Vector3(0, 0.008, z), U.mat(Color(0.86, 0.66, 0.26), 0.35, 0.8))
	for i in tray.size():
		var item := Goods.make(_tray_node, tray[i], Vector3(-0.145 + i * 0.097, 0.007, 0.03 if i % 2 else -0.03))
		item.scale = Vector3.ONE * 0.54


func tray_text() -> String:
	var lines := PackedStringArray()
	if haul.has("komur"):
		lines.append("Sırtında: kömür çuvalı   (Q: bırak)")
	elif bag_id() > 0:
		lines.append("Elinde valiz: %s, bilet %s   (Q: masaya bırak)" % [str(haul[0]).get_slice("|", 3), str(haul[0]).get_slice("|", 4)])
	elif not haul.is_empty():
		lines.append("Taşıyor: %s   (Q: bırak)" % ", ".join(haul.map(func(id): return Goods.ITEMS[id]["low"])))
	elif not tray.is_empty():
		lines.append("Tepside: %s   (Q: bırak)" % ", ".join(tray.map(func(id): return Goods.ITEMS[id]["name"])))
	elif mop and held == "" and not armed:
		lines.append("Elinde paspas   (Q: dolaba koy)")
	elif shovel and held == "" and not armed:
		lines.append("Elinde kürek   (Q: yerine as)")
	if trash > 0:
		lines.append("Çöp: %d/%d   (depodaki kutuya at)" % [trash, TRASH_MAX])
	if bomb:
		lines.append("TİK TAK EDEN KOLİ: %d sn   (geçide çık, Q: at)" % ceili(day.stories.bomb.get("left", 0.0)))
	if dirty > 0:
		lines.append("Kirli çarşaf: %d   (depodaki tekneye)" % dirty)
	if clean > 0:
		lines.append("Temiz çarşaf: %d   (oteldeki yataklara)" % clean)
	return "\n".join(lines)


## Ekranın altındaki kutular: [ad, adet, elde mi, dolu mu]
func slots_state() -> Array:
	var list: Array = [["Tabanca", "%d + %d şarjör" % [ammo, pocket["sarjor"]] if reloading <= 0.0 else "doluyor...", armed, true]]
	for i in bag().size():
		var id: String = bag()[i]
		list.append([{"ilkyardim": "İlk yardım", "civata": "Cıvata", "parca": "Yedek parça", "ampul": "Ampul", "tahta": "Tahta"}[id], "×%d" % in_slot(i), held == id and held_slot() == i, true])
	while list.size() < BAG:
		list.append(["", "boş", false, false])
	return list.slice(0, BAG)


func _use_passenger(person) -> void:
	if person == day.runaway.person and person != day.events.held:
		day.runaway.call_out(self)
		return
	if person == day.events.thief:
		day.events.confront(armed)
		return
	if person.status == "down" and person.papers.has("murdered"):
		day.murder.examine(person, self)
		return
	if person.status in ["down", "wounded"] or person.armed_now or person == day.events.held:
		return
	if day.hotel.use_person(person, self):
		return
	if person.status == "arrested":
		message.emit("Kelepçeli. Jandarmayı bekliyor.")
		return
	if not person.is_seated():
		message.emit("Uyuyor." if person.sleeping else "Önce yerine otursun.")
		return
	if not armed and day.stories.talk(person, self):
		return
	if not armed and not person.order.is_empty() and not person.order.get("dark", false) and tray.has(person.order["item"]):      # evrakına bakılmamış da olsa, yere yatmış da olsa
		_deliver(person)
		return
	if person.duck_goal and not armed:
		message.emit("Yerde yatıyor. Tehlike bitince mikrofondan “Tehlike geçti” de.")
		return
	if armed:
		day.events.threaten(person)
		return
	day.open_inspect(person, self)


func toggle_pistol() -> void:
	if tube:
		message.emit("Önce yangın tüpünü bırak (Q).")
		return
	armed = not armed
	held = ""
	click_blocked = false


## Ateş eder (tabanca elde olmalı).
func fire() -> void:
	if not armed or _cooldown > 0.0 or inspecting != null or outside:
		return
	if reloading > 0.0:
		return
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	_cooldown = 0.4
	_flash_time = 0.06
	counts[2] += 1
	_snd_shot.pitch_scale = randf_range(0.97, 1.03)
	_snd_shot.play()
	day.shoot(camera.global_position, -camera.global_basis.z, self)


## E tuşu / sol tık ile yapılan tek seferlik eylem.
func use_target() -> void:
	if target.is_empty():
		return
	match target["kind"]:
		"firebox":
			if not train.door_open:
				train.door_open = true
			elif holding_coal:
				train.throw_coal()
				holding_coal = false
				_throw = 0.35
				counts[1] += 1
			else:
				train.door_open = false
		"coal":
			if haul.has("komur"):
				train.tender = minf(train.tender + day.depot.SACK, train.tender_cap())
				train._snd_shovel.play()
				set_haul([])
				message.emit("Çuval boşaltıldı. Tenderde %d kg kömür var." % roundi(train.tender))
			elif not shovel_ready():
				message.emit("Önce kabinin arkasındaki küreği al." if not shovel else "Kürek için ellerini boşalt (Q).")
			elif holding_coal:
				message.emit("Kürek dolu. Ocağa götür.")
			elif train.take_coal():
				holding_coal = true
			else:
				message.emit("Kömür bitti! Durakta ikmal yap.")
		"reverser":
			if train.toggle_reverser():
				message.emit("Yön: " + ("İLERİ" if train.direction > 0 else "GERİ"))
			else:
				message.emit("Yön değiştirmek için tren tamamen durmalı.")
		"door":
			_use_door(target["door"])
		"item":
			_take_item(target["item"])
		"passenger":
			_use_passenger(target["person"])
		"slot":
			day.kitchen.use(day.kitchen.slots[target["index"]], self)
		"spitkey":
			day.kitchen.switch_spit(self)
		"fuse":
			var id: String = target["fuse"]
			train.set_fuse(id, not train.fuses[id])
		"printer":
			day.take_posters()
		"map":
			day.fx("map", self)
		"radio":
			day.roads.answer()
		"bolt":
			if pocket["civata"] > 0:
				start_fix("kazan|%d" % target["index"])
			else:
				message.emit("Yanında cıvata yok: depoda, sağ rafta.")
		"joint":
			var state: int = train.joints[target["joint"]]["bolts"][target["bolt"]]["state"]
			if train.gap_open(target["joint"]):
				message.emit("Vagonlar ayrı duruyor. Önce geri yanaş, tamponlar değsin." if not train.hanging(target["joint"]) else "Vagon daha vinçte, bekle.")
			elif state == 2 and pocket["civata"] <= 0:
				message.emit("Yanında cıvata yok: depoda, sağ rafta.")
			else:
				start_fix("kavrama|%d|%d|%d" % [target["joint"], target["bolt"], state])
		"window":
			if pocket["tahta"] > 0:
				start_fix("cam|%d" % target["index"])
			else:
				message.emit("Tahta lazım: depoda, sağdaki sehpada.")
		"bag":
			day.luggage.open(target["bag"], self)
		"mic":
			if train.powered("kabin"):
				day.fx("mic", self)
			else:
				message.emit(day.NO_POWER % "Megafon")
		"workshop":
			day.fx("shop", self)
		"staff":
			day.staff.hire(target["job"], self)
		"bar":
			if not haul.is_empty():
				_store_haul("bar")
			elif tray.size() >= TRAY_SIZE:
				message.emit("Tepsi dolu. Teslim et ya da Q ile bırak.")
			else:
				day.fx("bar", self)
		"cash":
			day.show_cash(self)
		"getoff":
			get_off(Vector2(-2.6, pos.y))
		"stepoff":
			var door: Dictionary = train.side_doors[target["side"]]
			if door["side"] > 0.0 and _platform_beside(door["s"]):
				message.emit("Bu tarafta peron var. Öbür kapıdan in.")
			else:
				get_off(Vector2(2.6 * float(door["side"]), door["s"]))
		"stepup":
			var door: Dictionary = train.side_doors[target["side"]]
			if not door["open"]:
				train.toggle_side(target["side"])
			else:
				on_ground = false
				forced += 1
				pos = Vector2(1.0 * float(door["side"]), door["s"])
		"outdoor":
			train.toggle_side(target["side"])
		"shovel":
			if shovel:
				hang_shovel()
			else:
				take_shovel()
		"tray":
			_use_tray(target["tray"])
		"bin":
			empty_trash()
		"hose":
			day.water.take(target, self)
		"cap":
			day.water.use_cap(target, self)
		"wc":
			day.wc.use(target["index"], self)
		"closet":
			use_closet(target["index"])
		"spot":
			day.wc.use_spot(target["spot"], self)
		"story":
			day.stories.use(target, self)
		"bed":
			day.hotel.use_bed(target["index"], self)
		"suitcase":
			day.hotel.use_bag(target["suitcase"], self)
		"locker":
			day.hotel.use_locker(target["index"], self)
		"phone":
			day.hotel.answer(self)
		"lift":
			day.hotel.elevator.use(target["floor"], self)
		"liftcab":
			day.hotel.elevator.use_inside(self)
		"deskbell":
			day.hotel.elevator.ring_desk()
		"oda_radyo":
			day.hotel.use_fix(target["index"], "radyo", self)
		"oda_musluk":
			day.hotel.use_fix(day.hotel.leak(), "musluk", self)
		"washer":
			day.hotel.wash(self)
		"clear":
			if not day.roads.needs_shovel():
				start_fix("ray")
		"log":
			day.fx("log", self)
		"freight":
			day.fx("freight", self)
		"climb":
			climb()
		"cross":
			cross_gap()
		"seat":
			sit(target)
		"fix":
			if target["what"] == "fener":
				if pocket["ampul"] > 0:
					day.fx("bulb", self)
				else:
					message.emit("Fener ampulü lazım: depoda, sağ alt rafta.")
			else:
				start_fix("parca|%s" % target["what"])
		"supply":
			day.depot.take_crate(target["item"], self)
		"sack":
			day.depot.take_sack(self, target["station"], target["n"])
		"porter":
			day.depot.hire(_station_index())
		"tube":
			day.kitchen.use_mount(self)
		"intercom":
			day.answer_intercom()
		"newspaper":
			day.read_news()
		"car":
			day.use_car(self)
		"emergency":
			train.emergency_brake()
			message.emit("İmdat freni çekildi! Gaz kesildi.")


## Tamir ekranını (küçük oyun) açar. Yedek parça yoksa iş uzun sürer.
func start_fix(job: String) -> void:
	if job.begins_with("parca|") or job.begins_with("mutfak|"):
		job += "|0" if pocket["parca"] > 0 else "|1"
	day.fx("fix|" + job, self)


## Tren dururken burundaki merdivenden ray kenarına iner.
func get_off(to: Vector2) -> void:
	if absf(train.speed) > 0.1 or train.yard:
		message.emit("Önce treni durdur." if not train.yard else "Vinç çalışıyor, bekle.")
		return
	if not haul.is_empty() or tube:
		message.emit("Önce elindekini bırak (Q).")
		return
	on_ground = true
	train.held = true
	forced += 1
	pos = to


func climb() -> void:
	on_ground = false
	forced += 1
	pos = Vector2(-1.45, clampf(pos.y, 4.4, 5.6))


func _station_index() -> int:
	return day.here()


func _say(person, line: String) -> void:
	day.say_to_all(person, line)
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = U.label(person.head, line, Vector3(0, 0.56, 0), 0.0021)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.width = 420.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_time = 3.0


## Y basılı: cepteki ilk yardım çantasıyla kendi yaranı sar.
func _heal(delta: float) -> void:
	var kit := held == "ilkyardim" and pad.captured() and pad.pressed("secondary")
	if not (kit or pad.pressed("heal")):
		healing = 0.0
		return
	if hp >= 99.5 and not bleeding:
		if pad.tapped("secondary") or pad.tapped("heal"):
			message.emit("Canın tam, çantayı boşa harcama.")
		healing = 0.0
		return
	if pocket["ilkyardim"] <= 0:
		if pad.tapped("heal"):
			message.emit("Cebinde ilk yardım çantası yok. Depodan al.")
		return
	healing += delta
	if healing >= HEAL_TIME:
		healing = 0.0
		pocket["ilkyardim"] -= 1
		bleeding = false
		hp = minf(hp + HEAL, 100.0)
		message.emit("Yaran sarıldı, kanama durdu.")


## Baygın arkadaşı ayıltır, yaralısını sarar.
func _aid(friend, delta: float) -> void:
	if pocket["ilkyardim"] <= 0:
		if aiding == 0.0:
			message.emit("Cebinde ilk yardım çantası yok. Depodan ya da peron deposundan al.")
		aiding = 0.001
		return
	aiding += delta
	if aiding < AID_TIME:
		return
	aiding = 0.0
	pocket["ilkyardim"] -= 1
	day.revive(friend, self)


func _handle_controls(delta: float) -> void:
	var mouse := pad.captured()
	if click_blocked and not pad.pressed("primary"):
		click_blocked = false
	var kit := held == "ilkyardim"
	var left := mouse and not click_blocked and not armed and not tube and not kit
	var kind: String = target.get("kind", "")

	if not remote and Input.is_action_just_pressed("lantern"):
		lantern = not lantern
		_lamp.visible = lantern
	if not remote and Input.is_action_just_pressed("posters"):
		day.hud.toggle_posters(day)
	if not remote and Input.is_action_just_pressed("case"):
		day.case_ui.open()
	var holding := pad.pressed("interact")
	for i in BAG:
		if pad.tapped("slot%d" % (i + 1)):
			take_slot(i)
	# İlk yardım: elde çantayla sol tık ya da E basılı
	var caring := holding or (kit and mouse and not click_blocked and pad.pressed("primary"))
	if kind == "friend" and caring and is_instance_valid(target["friend"]) and target["friend"].needs_aid():
		_aid(target["friend"], delta)
	else:
		aiding = 0.0
	if kind == "valve" and (holding or (left and pad.pressed("primary"))):
		train.venting = true
	if kind == "points" and holding:
		day.roads.turn_points(target["line"], delta)
		_doing["points"] = true
	elif _doing.erase("points"):
		day.roads.turning = 0.0
	digging = kind == "clear" and holding and shovel_ready() and day.roads.needs_shovel()
	if digging:
		day.roads.clear_track(delta)      # yarım kalan iş durur, sonra sürer
		if _throw <= 0.0:      # her savuruşta kürek sesi
			_throw = 0.6
			counts[1] += 1
			train._snd_shovel.play()
	if kind == "passenger" and caring and target["person"].status == "wounded":
		day.events.treat(target["person"], delta, self)
		_doing["treat"] = true
	elif _doing.erase("treat"):
		day.events.treating = 0.0
	_heal(delta)
	if not remote and Input.is_action_just_pressed("view"):
		outside = not outside
	if pad.tapped("drop"):
		if tube:
			drop_tube()
			message.emit("Tüp yerine asıldı.")
		else:
			drop_item()
	_spraying = tube and mouse and not click_blocked and not outside and pad.pressed("primary") and tube_left > 0.0
	if _spraying:
		day.kitchen.spray(delta, camera, self)
		if not _snd_spray.playing:
			_snd_spray.play()
	# Teslim olanı kelepçele: E basılı
	if day.events.held != null:
		if pad.pressed("interact") and kind == "passenger" and target["person"] == day.events.held:
			day.events.cuff(delta)
			_doing["cuff"] = true
		elif _doing.erase("cuff"):
			day.events.cuffing = 0.0
	if pad.tapped("pistol"):
		toggle_pistol()
	if armed and mouse and not click_blocked and pad.tapped("primary"):
		fire()
	if pad.tapped("interact") or (left and pad.tapped("primary")):
		use_target()
		if inspecting != null:
			return

	var up := 0.0
	var brake := 0.0
	if kind == "regulator":
		if left and pad.pressed("primary"):
			up += 1.0
		if mouse and not kit and pad.pressed("secondary"):
			up -= 1.0
	elif kind == "brake":
		if left and pad.pressed("primary"):
			brake += 1.0
		if mouse and not kit and pad.pressed("secondary"):
			brake -= 1.0

	var keys := pad.axis("reg_down", "reg_up")
	if armed:      # tabanca eldeyken R şarjör değiştirir
		if pad.tapped("reg_up"):
			reload()
		keys = minf(keys, 0.0)
	var brake_keys := pad.axis("brake_down", "brake_up")
	var horn := pad.pressed("whistle")
	if day.phase == "ready" and in_cab() and (pad.tapped("whistle") or (pad.tapped("reg_up") and not armed) \
			or (kind == "whistle" and (pad.tapped("interact") or (left and pad.tapped("primary"))))):
		day.depart()
	if at_controls():
		up += keys
		brake += brake_keys
	else:
		if keys != 0.0 or brake_keys != 0.0:
			message.emit("Kumandalar için lokomotife dön.")
	train.regulator = clampf(train.regulator + clampf(up, -1.0, 1.0) * 0.5 * delta, 0.0, 1.0)
	train.brake = clampf(train.brake + clampf(brake, -1.0, 1.0) * 0.8 * delta, 0.0, 1.0)
	if horn and not in_cab():
		horn = false
		if pad.tapped("whistle"):
			message.emit("Düdük yalnız lokomotif kabininden çalınır.")
	if horn or (kind == "whistle" and (pad.pressed("interact") or (left and pad.pressed("primary")))):
		train.whistling = true


func kit_in_hand() -> bool:
	return held == "ilkyardim"


func _update_prompt() -> void:
	prompt = ""
	if target.is_empty():
		return
	match target["kind"]:
		"firebox":
			if not train.door_open:
				prompt = "[E] Ocak kapağını aç"
			elif holding_coal:
				prompt = "[E] Kömürü ocağa at"
			else:
				prompt = "[E] Kapağı kapat"
		"coal":
			if haul.has("komur"):
				prompt = "[E] Çuvalı boşalt"
			elif train.tender <= 0.0:
				prompt = "Kömür bitti!"
			else:
				prompt = "Kürek dolu: ocağa götür" if holding_coal else ("[E] Küreğe kömür al   (%d kg kaldı)" % roundi(train.tender) if shovel_ready() else "Kömür: önce kabindeki küreği al")
		"regulator":
			prompt = "GAZ %%%d\nSol tık / R: aç     Sağ tık / F: kapat" % roundi(train.regulator * 100.0)
		"brake":
			prompt = "FREN %%%d\nSol tık / T: sık     Sağ tık / G: bırak" % roundi(train.brake * 100.0)
		"reverser":
			prompt = "[E] Yönü değiştir (şu an: %s)" % ("İLERİ" if train.direction > 0 else "GERİ")
		"whistle":
			prompt = "SOL TIK: düdüğü çal, kapılar kapansın" if day.phase == "ready" else "SOL TIK: düdük (basılı tut: uzun)"
		"door":
			prompt = "[E] Kapıyı kapat" if target["door"]["open"] else "[E] Kapıyı aç"
		"item":
			var id: String = target["item"]
			var name: String = Goods.ITEMS[id]["name"]
			if not haul.is_empty():
				prompt = "[E] Kolileri rafa koy"
			else:
				prompt = "%s: raf boş" % name if train.count[id] <= 0 else "[E] %s al   (%d tane var)" % [name, train.count[id]]
		"map":
			prompt = "[E] Haritaya bak, sapma işaretle"
		"radio":
			prompt = "Telsiz: kabinin elektriği yok" if not train.powered("kabin") else ("[E] Telsize cevap ver" if day.roads.calling else "Telsiz")
		"bolt":
			prompt = "[E] Yeni cıvata tak" if pocket["civata"] > 0 else "Cıvata atmış: depodan cıvata al"
		"joint":
			var part: Dictionary = train.joints[target["joint"]]["bolts"][target["bolt"]]
			if part["state"] == 1:
				prompt = "[E] Gevşek cıvatayı sık"
			elif train.gap_open(target["joint"]):
				prompt = "Önce vagonlara yanaş" if not train.hanging(target["joint"]) else "Vagon vinçte"
			else:
				prompt = "[E] Yeni cıvata tak" if pocket["civata"] > 0 else "Cıvata düşmüş: depodan cıvata al"
		"cross":
			prompt = "[E] Raylardan yürü, %s geç" % ("arkadaki vagonlara" if target["front"] else "öne")
		"seat":
			prompt = "[E] Otur   (kalkmak için yürü)"
		"clear":
			prompt = day.roads.clear_prompt(shovel_ready())
		"shovel":
			prompt = "[E] Küreği as" if shovel else "[E] Küreği al"
		"outdoor":
			prompt = "[E] Dış kapıyı %s" % ("kapat" if train.side_doors[target["side"]]["open"] else "aç")
		"stepoff":
			prompt = "[E] Trenden in" if absf(train.speed) <= 0.1 else "Tren giderken inilmez, önce durdur"
		"stepup":
			prompt = "[E] Trene bin" if train.side_doors[target["side"]]["open"] else "[E] Kapıyı aç"
		"story":
			prompt = day.stories.prompt(target)
		"hose":
			prompt = day.water.prompt_hose(target, self)
		"cap":
			prompt = day.water.prompt_cap(target, self)
		"wc":
			prompt = day.wc.prompt(target["index"], self)
		"closet":
			prompt = "[E] Paspası koy" if mop else ("[E] Paspası al" if not train.closets[target["index"]]["taken"] else "Hizmet dolabı: paspas alınmış")
		"spot":
			prompt = day.wc.prompt_spot(target["spot"], self)
		"bed":
			prompt = day.hotel.prompt_bed(target["index"], self)
		"suitcase":
			prompt = day.hotel.prompt_bag(target["suitcase"], self)
		"locker":
			prompt = day.hotel.prompt_locker(target["index"], self)
		"phone":
			prompt = day.hotel.prompt_phone()
		"lift":
			prompt = day.hotel.elevator.prompt(target["floor"], self)
		"liftcab":
			prompt = day.hotel.elevator.prompt_inside(self)
		"deskbell":
			prompt = "[E] Zile bas"
		"oda_radyo":
			prompt = day.hotel.prompt_fix(target["index"], "radyo")
		"oda_musluk":
			prompt = day.hotel.prompt_fix(day.hotel.leak(), "musluk")
		"washer":
			prompt = day.hotel.wash_prompt(self)
		"log":
			prompt = "[E] Seyir defteri: ağırlık ve elektrik hesabı"
		"freight":
			prompt = "[E] Yük memuru: teslimat işleri" if train.cargo.is_empty() else "Yük memuru\nYükümüz: %s, %d ton" % [train.cargo["name"], train.cargo["weight"]]
		"tray":
			prompt = _tray_prompt(target["tray"])
		"bin":
			prompt = ("[E] Çöpleri at (%d)" % trash if trash > 0 else "Çöp kutusu") + "\nTemizlik: %d/100   Vagonlarda %d çöp var" % [roundi(day.hygiene), train.trash_count()]
		"supply":
			var id: String = target["item"]
			prompt = "[E] %s al   (tanesi %d kr)\nTrende: %d / %d        Kasa: %d kr" % [Goods.ITEMS[id]["name"], Goods.COST[id], train.count[id], train.cap(id), day.cash]
		"sack":
			prompt = "[E] Bu çuvalı sırtla (%d kg, 1 kr)\nTenderde: %d / %d kg" % [roundi(day.depot.SACK), roundi(train.tender), roundi(train.tender_cap())]
		"porter":
			var price: int = day.depot.fee()
			if day.depot.busy:
				prompt = "Hamallar çalışıyor"
			else:
				prompt = "[E] Hamallara yüklet: %d kr (kömür ve depo dolsun)\nKasa: %d kr%s" % [price, day.cash, "   yettiği kadar yüklenir" if price > day.cash else ""] if price > 0 else "Tren dolu, iş yok"
		"friend":
			var p = target["friend"]
			var name: String = p.nick if p.nick != "" else "Arkadaşın"
			if aiding > 0.0 and pocket["ilkyardim"] > 0:
				prompt = "%s: ilk yardım yapılıyor  %%%d" % [name, roundi(aiding / AID_TIME * 100.0)]
			elif pocket["ilkyardim"] > 0:
				prompt = "%s %s\n%s" % [name, "BAYGIN" if p.down else "yaralı", "SOL TIK basılı tut: ilk yardım" if kit_in_hand() else "%d: çantayı eline al, sonra SOL TIK basılı" % slot_key("ilkyardim")]
			else:
				prompt = "%s BAYGIN: depodan ilk yardım çantası getir" % name
		"passenger":
			prompt = _passenger_prompt(target["person"])
		"slot":
			prompt = day.kitchen.prompt(day.kitchen.slots[target["index"]], tray)
		"spitkey":
			prompt = day.kitchen.spit_prompt()
		"fuse":
			for info: Array in train.FUSES:
				if info[0] == target["fuse"]:
					prompt = "[E] %s: %s   (%d kW)\n%s" % [info[1], "KAPAT" if train.fuses[info[0]] else "AÇ", train.kw(info[0]), info[2]]
		"printer":
			prompt = "Yazıcı: kabinin elektriği yok" if not train.powered("kabin") else ("[E] İlanları al" if not day.printed.is_empty() else "İlan yazıcısı")
		"valve":
			prompt = "[E] basılı tut: buhar boşalt   (%.1f bar)" % train.pressure
		"fix":
			var what: String = target["what"]
			if what == "fener":
				prompt = "[E] Ampulü değiştir" if pocket["ampul"] > 0 else "Ampul patlamış: depodan fener ampulü al"
			else:
				prompt = "%s hasarlı\n[E] Tamir et%s" % [day.faults.NAMES[what], "" if pocket["parca"] > 0 else " (yedek parça yok, uzun sürer)"]
		"tube":
			prompt = "[E] Tüpü as" if tube else ("[E] Yangın tüpünü al" if day.kitchen.tubes > 0 else "Tüp kalmadı")
		"intercom":
			prompt = "İnterkom: kabinin elektriği yok" if not train.powered("kabin") else ("[E] İnterkomu aç" if not day.messages.is_empty() else "İnterkom (Umum Müdürlük)")
		"newspaper":
			prompt = "[E] Gazeteyi oku"
		"car":
			prompt = "" if seat.has("car") else ("[E] Arabaya bin, eve git" if day.phase == "done" else "Araban. Sefer bitince eve bununla dönersin.")
		"emergency":
			prompt = "[E] İmdat freni"
		"window":
			prompt = "[E] Kırık camı tahtayla kapat" if pocket["tahta"] > 0 else "Cam kırık, yolcular üşüyor: depodan tahta al"
		"bag":
			prompt = day.luggage.prompt(target["bag"])
		"mic":
			prompt = "[E] Megafon: yolculara anons yap" if train.powered("kabin") else "Megafon: kabinin elektriği yok"
		"staff":
			prompt = day.staff.prompt(target["job"])
		"workshop":
			prompt = "[E] Cer Atölyesi: treni yükselt, vagon al\nKasa: %d kr" % day.cash
		"bar":
			prompt = "[E] İçki hazırla" if haul.is_empty() else "[E] Şişeleri rafa koy"
		"cash":
			prompt = "[E] Trenin kasası: %d kr   (kota %d kr)" % [day.cash, day.quota]
		"getoff":
			prompt = "[E] Trenden in" if absf(train.speed) <= 0.1 else "Merdiven (tren dururken inilir)"
		"climb":
			prompt = "[E] Trene bin"
		"points":
			prompt = day.roads.points_prompt(target["line"])


func _tray_prompt(index: int) -> String:
	if not train.trays.has(index):
		return ""
	if train.trays[index][0] == "trash":
		return "[E] Çöpü topla"
	var person = train.seats[index]["person"]
	if person == null or person.order.is_empty():
		return ""
	if person.order.get("dark", false):
		return "Karanlıkta yiyemiyor: vagonun elektriğini aç"
	var id: String = person.order["item"]
	return "[E] Tepsiye %s koy" % Goods.ITEMS[id]["low"] if tray.has(id) else "%s bekliyor" % Goods.ITEMS[id]["name"]


func _passenger_prompt(person) -> String:
	if person == day.runaway.person and person != day.events.held:
		return day.runaway.prompt(self)
	if person == day.events.thief:
		if person == day.events.held:
			return "[E] BASILI TUT: kelepçele  %%%d" % roundi(day.events.cuffing / day.events.CUFF_TIME * 100.0)
		if day.events.thief_state in ["surrender", "cuffed", "down"]:
			return "Hırsız yakalandı"
		return "[E] Hırsızı yakala!"
	if person.status == "wounded":
		return ("SOL TIK" if kit_in_hand() else "[E]") + " BASILI TUT: yarasını sar  %%%d" % roundi(day.events.treating / day.events.TREAT_TIME * 100.0) if pocket["ilkyardim"] > 0 else "Yaralı: depodan ilk yardım çantası al"
	if person.status == "down":
		return "Ölmüş" if not person.papers.has("murdered") else "[E] Cesedi incele"
	if person.status == "arrested":
		return "Kelepçeli"
	if person == day.events.held:
		return "[E] BASILI TUT: kelepçele  %%%d" % roundi(day.events.cuffing / day.events.CUFF_TIME * 100.0)
	var stay: String = day.hotel.person_prompt(person, self)
	if stay != "":
		return stay
	if person.sleeping:
		return "Uyuyor"
	if person.armed_now or not person.is_seated():
		return ""
	if armed:
		return "[E] “Eller yukarı!”"
	var tale: String = day.stories.person_prompt(person, self)
	if tale != "":
		return tale
	if person.order.get("dark", false):
		return "[E] Evraka bak\nKaranlıkta yiyemiyor: vagonun elektriğini aç"
	if not person.order.is_empty():
		var name: String = Goods.ITEMS[person.order["item"]]["name"]
		return "[E] %s ver" % name if tray.has(person.order["item"]) else "[E] Evraka bak\n" + ("%s istiyor (bar vagonunda hazırla)" if Goods.ITEMS[person.order["item"]].has("drink") else "%s istiyor (personel vagonunda yap)" if Goods.ITEMS[person.order["item"]].has("cook") or Goods.ITEMS[person.order["item"]].has("made") else "%s istiyor (depo vagonunda)") % name
	if person.status == "new":
		return "[E] Hoş geldiniz de, evrak iste"
	return "[E] Evraka tekrar bak"
