extends Node3D
## Eklemli bir yolcu: oturur, kalkar, yürür, sipariş için el sallar, gerekirse
## tabanca çeker. -Z yönüne bakar. Görünüşü "look" sözlüğünden gelir.

const U = preload("res://scripts/util.gd")
const Papers = preload("res://scripts/papers.gd")
const Goods = preload("res://scripts/goods.gd")

const SKIN := [Color(0.95, 0.76, 0.6), Color(0.85, 0.64, 0.46), Color(0.7, 0.5, 0.35), Color(0.98, 0.83, 0.7)]
const SHIRT := [Color(0.75, 0.2, 0.2), Color(0.2, 0.4, 0.75), Color(0.2, 0.55, 0.3), Color(0.9, 0.7, 0.2),
		Color(0.55, 0.3, 0.6), Color(0.85, 0.85, 0.82), Color(0.15, 0.5, 0.55), Color(0.9, 0.45, 0.25)]
const PANTS := [Color(0.15, 0.18, 0.28), Color(0.25, 0.2, 0.16), Color(0.1, 0.1, 0.11), Color(0.4, 0.42, 0.45)]
const HAIR := [Color(0.05, 0.035, 0.025), Color(0.45, 0.24, 0.08), Color(0.93, 0.74, 0.28), Color(0.7, 0.7, 0.72)]

const STAND_HIP := 0.88
const SIT_HIP := 0.56       # koltuk yüksekliği 0.5

static var train_rock := 0.0   # tren hızlandıkça oturanlar hafif sallanır

var head: Node3D
var body: Node3D
var look: Dictionary = {}
var seat: Dictionary = {}     # ayrılan koltuk
var order: Dictionary = {}    # bekleyen sipariş (boşsa yok)
var papers: Dictionary = {}   # kimlik ve bilet
var crown := 0.0              # şapka payı: işaret ve sipariş yazısı üstünde durur
var rich := false             # VIP yolcu (look["rich"])
var status := "new"           # new, ok, rejected, arrested, wounded, down
var healed_status := "ok"     # yarası sarılınca döneceği durum
var evaluated := false        # bir durakta denetimden geçti mi
var facing_player := false    # kontrol sırasında başını çevirmez
var armed_now := false
var hands_up := false
var cuffed := false
var has_loot := false
var dest := 0                # ineceği durağın numarası

var rail_train = null         # trende vagonlar arası yürürken
var rail_pos := Vector2.ZERO  # (x, trenin burnundan uzaklık)

var tall := 1.0                # boyu (çocuk 0.64)
var rail_y := 1.2             # bastığı zemin (üst katta daha yüksek)
var _climb_to := 1.2
var sleeping := false         # yatakta uyuyor
var bunk := -1                # ayrılan yatak (yoksa -1)
var _rail_path: Array[Vector2] = []
var _heading := 0.0
var _legs: Array = []         # [kalça, diz]
var _arms: Array = []
var _sit := 0.0               # 0 ayakta, 1 oturuyor
var _sit_goal := 0.0
var _path: Array[Vector3] = []
var _speed := 1.4
var _delay := 0.0
var _done := Callable()
var _stride := 0.0
var _time := 0.0
var _phase := 0.0
var _fall := 0.0              # 0 ayakta, 1 yerde
var _fall_dir := 1.0          # 1 sırtüstü, -1 yüzükoyun
var _rising := false
var _from := Vector3.ZERO     # düştüğü yer
var _to := Vector3.ZERO
var _muzzle: Node3D
var _muzzle_time := 0.0
var _load: Node3D             # hamalın sırtındaki yük
var carrying := false
var duck_goal := false         # koltuğun önünde yere yatmış
var duck_in := 0.0            # kaç sn sonra yatar / kalkar
var _duck := 0.0
var eating := false            # önündeki tepsiden yiyor
var crouching := false         # arkadaş çömelmiş yürüyor
var _crouch := 0.0
var mounted := false           # atın üstünde (look["horse"])
var gallop := 0.0              # atın hızı (m/sn); konumunu riders.gd verir
var _horse: Node3D
var _torch: Node3D
var _case: Node3D             # elindeki valiz
var _marker: Label3D
# --- İnternetten oynarken ---
var led := false               # gündelikçi: yerini staff.gd yürütür
var working := false:          # paspas, tamir ya da bilet hareketi
	set(on):
		working = on
		if _tool != null and look.get("job", "") != "temizlik":
			_tool.visible = on
		if _box != null:      # çalışırken çantayı yere koyar
			_box.position = Vector3(-0.32, -0.75, -0.1) if on else Vector3(-0.27, -0.27, 0)
var _tool: Node3D
var _box: Node3D                # teknikerin alet çantası
var puppet := false           # hareketini başka bilgisayar yönetiyor
var shots := 0                # kaç kez ateş etti (alev parlaması için)
var holding := ""             # arkadaşın elindeki: silah, tup, komur, koli
var _net_pos := Vector3.ZERO
var _net_turn := Vector3.ZERO
var _net_rail := Vector2.ZERO
var _net_heading := 0.0
var _net_lift := 1.2          # raylı konumda zemin yüksekliği
var _net_moving := false
var _net_fall := 0.0
var urge := false:             # tuvalete sıkıştı, gidemiyor
	set(on):
		if on != urge:
			urge = on
			_show_urge()
var _urge: Label3D
var _want: Label3D            # istediği şey
var _clock: Label3D           # altındaki kalan süre
var _want_time := 0.0
var _hold_node: Node3D
var _statues := {}            # kıpırdamadan duran gövde: tek parça çizilir (hız için) "otur" / "ayakta" -> mesh
var _frozen := ""
var _still := 0
var _limbs: Array = []        # heykelin yerine geçtiği parçalar
var _sack: Node3D
var _rifle: Node3D


func setup(rng: RandomNumberGenerator, sitting: bool, the_look: Dictionary = {}) -> void:
	look = the_look if not the_look.is_empty() else Papers.random_look(rng)
	var female: bool = look["female"]
	rich = look.get("rich", false)
	crown = 0.17 if rich else (0.09 if look.get("enemy", false) else 0.0)
	tall = 0.64 if look.get("child", false) else 1.0
	scale = Vector3.ONE * tall
	var uniform: bool = look.get("uniform", false)
	var skin := U.mat(SKIN[look["skin"]])
	var khaki := Color(0.44, 0.42, 0.24) if not look.get("enemy", false) else Color(0.3, 0.34, 0.33)
	var thief: bool = look.get("thief", false)
	var shirt := U.mat(khaki if uniform else (Color(0.17, 0.16, 0.15) if thief else SHIRT[look["shirt"]]))
	var pants := U.mat(khaki.darkened(0.25) if uniform else PANTS[look["pants"]])
	if rich and not female:      # frak
		shirt = U.mat(Color(0.03, 0.03, 0.04), 0.35)
		pants = U.mat(Color(0.09, 0.09, 0.1))
	var hair := U.mat(HAIR[look["hair"]])
	var dark := U.mat(Color(0.05, 0.05, 0.06), 0.3)

	body = U.node(self)
	U.box(body, Vector3(0.36, 0.5, 0.22), Vector3(0, 0.27, 0), shirt)
	if female:
		U.box(body, Vector3(0.39, 0.24, 0.26), Vector3(0, -0.02, 0), shirt)
	for side: float in [-1.0, 1.0]:
		var arm := U.node(body, Vector3(0.23 * side, 0.48, 0))
		U.box(arm, Vector3(0.09, 0.3, 0.11), Vector3(0, -0.14, 0), shirt)
		U.box(arm, Vector3(0.08, 0.26, 0.09), Vector3(0, -0.41, 0), skin)
		_arms.append(arm)
		var thigh := U.node(self, Vector3(0.09 * side, STAND_HIP, 0))
		U.box(thigh, Vector3(0.14, 0.44, 0.15), Vector3(0, -0.19, 0), pants)
		var shin := U.node(thigh, Vector3(0, -0.4, 0))
		U.box(shin, Vector3(0.12, 0.46, 0.13), Vector3(0, -0.22, 0), pants)
		U.box(shin, Vector3(0.13, 0.08, 0.24), Vector3(0, -0.45, -0.05), dark)
		_legs.append([thigh, shin])

	head = U.node(body, Vector3(0, 0.66, 0))
	U.sphere(head, 0.135, Vector3.ZERO, skin)
	U.sphere(head, 0.14, Vector3(0, 0.035, 0.028), hair)
	U.box(head, Vector3(0.2, 0.045, 0.06), Vector3(0, 0.098, -0.092), hair)      # kâkül
	for side: float in [-1.0, 1.0]:
		U.sphere(head, 0.018, Vector3(0.047 * side, 0.008, -0.128), dark)
		U.box(head, Vector3(0.05, 0.012, 0.012), Vector3(0.047 * side, 0.042, -0.13), hair)
	U.box(head, Vector3(0.045, 0.01, 0.012), Vector3(0, -0.07, -0.128), U.mat(Color(0.55, 0.2, 0.2)))
	if female:
		U.box(head, Vector3(0.25, 0.3, 0.1), Vector3(0, -0.07, 0.095), hair)
		for side: float in [-1.0, 1.0]:
			U.box(head, Vector3(0.05, 0.26, 0.09), Vector3(0.128 * side, -0.05, 0.01), hair)
	if look["mustache"]:
		for side: float in [-1.0, 1.0]:
			U.box(head, Vector3(0.058, 0.024, 0.022), Vector3(0.028 * side, -0.047, -0.134), hair,
					Vector3(0, 0, -0.22 * side))
	if look["beard"]:
		U.box(head, Vector3(0.14, 0.075, 0.06), Vector3(0, -0.108, -0.095), hair)
		for side: float in [-1.0, 1.0]:
			U.box(head, Vector3(0.035, 0.11, 0.07), Vector3(0.108 * side, -0.052, -0.07), hair)
	if look["glasses"]:
		var frame := U.mat(Color(0.75, 0.6, 0.2), 0.3, 0.8)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.028
		ring.outer_radius = 0.037
		ring.rings = 20
		ring.ring_segments = 6
		for side: float in [-1.0, 1.0]:
			U.mesh(head, ring, Vector3(0.047 * side, 0.008, -0.146), frame, Vector3(PI / 2.0, 0, 0))
		U.box(head, Vector3(0.022, 0.007, 0.007), Vector3(0, 0.012, -0.146), frame)
	match int(look.get("mark", 0)):      # ben ya da yara izi (sol yanak: x eksi)
		1, 2:
			U.sphere(head, 0.011, Vector3(-0.07 if look["mark"] == 1 else 0.07, -0.04, -0.108), dark)
		3:
			U.box(head, Vector3(0.011, 0.075, 0.012), Vector3(-0.055, 0.04, -0.134), U.mat(Color(0.52, 0.16, 0.13)), Vector3(0, 0, 0.5))
		4:
			U.box(head, Vector3(0.011, 0.07, 0.012), Vector3(0.078, -0.03, -0.108), U.mat(Color(0.52, 0.16, 0.13)), Vector3(0, 0.6, -0.7))
		5:
			U.box(head, Vector3(0.052, 0.01, 0.012), Vector3(0.002, -0.018, -0.133), U.mat(Color(0.52, 0.16, 0.13)), Vector3(0, 0, 0.35))
		6:
			U.box(head, Vector3(0.011, 0.045, 0.014), Vector3(-0.03, -0.097, -0.094 if not look["beard"] else -0.124), U.mat(Color(0.52, 0.16, 0.13)), Vector3(-0.6 if not look["beard"] else 0.0, 0, 0.6))
	if rich:
		_dress_up(female)
	if thief:      # kasket ve yüz mendili
		U.cyl(head, 0.15, 0.06, Vector3(0, 0.135, 0), U.mat(Color(0.3, 0.27, 0.22)))
		U.box(head, Vector3(0.16, 0.025, 0.09), Vector3(0, 0.11, -0.15), U.mat(Color(0.3, 0.27, 0.22)))
		U.box(body, Vector3(0.2, 0.08, 0.25), Vector3(0, 0.52, -0.01), U.mat(Color(0.6, 0.1, 0.08)))
	if look.get("rifle", false):      # otomatik tüfek, iki elde
		_rifle = U.node(body, Vector3(0.05, 0.24, -0.24))
		var gun := U.mat(Color(0.13, 0.13, 0.14), 0.35, 0.7)
		var stock_wood := U.mat(Color(0.34, 0.19, 0.08), 0.6)
		U.cyl(_rifle, 0.018, 0.5, Vector3(0, 0.02, -0.12), gun, Vector3(PI / 2, 0, 0))
		U.cyl(_rifle, 0.03, 0.26, Vector3(0, 0.02, -0.16), gun, Vector3(PI / 2, 0, 0))
		U.box(_rifle, Vector3(0.045, 0.07, 0.24), Vector3(0, 0, 0.08), gun)
		U.box(_rifle, Vector3(0.035, 0.18, 0.05), Vector3(0, -0.12, 0.02), gun, Vector3(0.15, 0, 0))
		U.box(_rifle, Vector3(0.04, 0.09, 0.24), Vector3(0, -0.03, 0.28), stock_wood, Vector3(0.15, 0, 0))
		_rifle.rotation = Vector3(-0.35, 0.75, 0)
	if look.get("enemy", false):      # kürk kalpak, çapraz fişeklik
		U.cyl(head, 0.15, 0.17, Vector3(0, 0.17, 0), U.mat(Color(0.07, 0.06, 0.055), 1.0), Vector3.ZERO, 0.165)
		U.box(head, Vector3(0.05, 0.05, 0.02), Vector3(0, 0.18, -0.16), U.mat(Color(0.75, 0.1, 0.08)))
		U.box(body, Vector3(0.07, 0.6, 0.25), Vector3(0, 0.28, 0), U.mat(Color(0.32, 0.19, 0.08)), Vector3(0, 0, -0.6))
	elif uniform:
		U.cyl(head, 0.135, 0.09, Vector3(0, 0.14, 0), U.mat(khaki.darkened(0.15)))
		U.box(body, Vector3(0.05, 0.9, 0.05), Vector3(0.12, 0.35, 0.16), U.mat(Color(0.3, 0.18, 0.08)), Vector3(0, 0, 0.35))
		U.box(body, Vector3(0.38, 0.06, 0.24), Vector3(0, 0.05, 0), dark)

	if look.get("lantern", false):      # belindeki fener karanlıkta yerini belli eder
		var lantern := U.node(body, Vector3(-0.24, 0.02, -0.05))
		U.sphere(lantern, 0.06, Vector3.ZERO, U.glow(Color(1.0, 0.7, 0.3), 4.0))
		var shine := OmniLight3D.new()
		shine.light_color = Color(1.0, 0.72, 0.4)
		shine.light_energy = 1.4
		shine.omni_range = 3.6
		shine.position = Vector3(-0.2, 0.35, -0.5)
		lantern.add_child(shine)
	if look.get("horse", false):
		_horse = U.node(self)
		horse(_horse, look.get("coat", 0))
		_torch = U.node(body, Vector3(-0.3, -0.08, -0.12))      # karanlıkta yerini belli eden meşale
		_torch.rotation = Vector3(-0.15, 0, 0.12)
		U.cyl(_torch, 0.022, 0.75, Vector3(0, 0.25, 0), U.mat(Color(0.3, 0.19, 0.1)))
		U.sphere(_torch, 0.075, Vector3(0, 0.68, 0), U.glow(Color(1.0, 0.5, 0.12), 4.0))
		U.sphere(_torch, 0.045, Vector3(0, 0.78, 0), U.glow(Color(1.0, 0.75, 0.3), 5.0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.28)
		light.light_energy = 2.2
		light.omni_range = 6.5
		light.position = Vector3(-0.35, 0.8, -0.3)
		_torch.add_child(light)
		mounted = true
	U.bake(self)
	if look.has("job"):
		_job_clothes(look["job"])
	add_to_group("kisi")
	_phase = rng.randf() * TAU
	_sit = 1.0 if sitting else 0.0
	_sit_goal = _sit
	_pose(false)


## Gündelikçinin kasketi, önlüğü ve aleti.
func _job_clothes(job: String) -> void:
	var tone := U.mat({"temizlik": Color(0.35, 0.42, 0.4), "bilet": Color(0.08, 0.1, 0.22), "teknik": Color(0.2, 0.26, 0.42)}[job], 0.8)
	var brass := U.mat(Color(0.88, 0.68, 0.25), 0.3, 0.85)
	var wear := U.node(head)
	U.cyl(wear, 0.15, 0.07, Vector3(0, 0.13, 0), tone)
	U.box(wear, Vector3(0.2, 0.015, 0.1), Vector3(0, 0.1, -0.16), tone)
	if job == "bilet":
		U.sphere(wear, 0.022, Vector3(0, 0.14, -0.15), brass)
	U.bake(wear)
	var apron := U.node(body)
	U.box(apron, Vector3(0.3, 0.5 if job != "bilet" else 0.24, 0.02), Vector3(0, 0.16 if job != "bilet" else 0.34, -0.122), tone)
	for y: float in [0.3, 0.38] if job == "bilet" else []:
		U.sphere(apron, 0.014, Vector3(0, y, -0.135), brass)
	U.bake(apron)
	_tool = U.node(body)
	match job:
		"temizlik":
			_tool.position = Vector3(0.2, -0.75, -0.34)
			load("res://scripts/train_builder.gd").mop_model(_tool)
		"bilet":
			_tool.position = Vector3(0, 0.2, -0.42)
			U.box(_tool, Vector3(0.2, 0.012, 0.14), Vector3.ZERO, U.mat(Color(0.93, 0.89, 0.76)), Vector3(0.5, 0, 0))
		"teknik":
			_tool.position = Vector3(0.12, 0.22, -0.5)
			U.box(_tool, Vector3(0.035, 0.26, 0.02), Vector3.ZERO, U.mat(Color(0.6, 0.62, 0.65), 0.3, 0.8))
			U.cyl(_tool, 0.045, 0.025, Vector3(0, 0.14, 0), U.mat(Color(0.6, 0.62, 0.65), 0.3, 0.8), Vector3(PI / 2, 0, 0), -1.0, 6)
	U.bake(_tool)
	_tool.visible = job == "temizlik"
	if job != "teknik":
		return
	_box = U.node(body, Vector3(-0.27, -0.27, 0))
	var red := U.mat(Color(0.62, 0.13, 0.08), 0.45, 0.3)
	var steel := U.mat(Color(0.6, 0.62, 0.65), 0.3, 0.8)
	U.box(_box, Vector3(0.17, 0.15, 0.4), Vector3.ZERO, red)
	for side: float in [-1.0, 1.0]:      # eğimli kapak
		U.box(_box, Vector3(0.1, 0.015, 0.4), Vector3(0.042 * side, 0.095, 0), red, Vector3(0, 0, -0.45 * side))
	for z: float in [-0.12, 0.12]:
		U.box(_box, Vector3(0.18, 0.05, 0.03), Vector3(0, 0.05, z), steel)
		U.cyl(_box, 0.01, 0.09, Vector3(0, 0.15, z), steel, Vector3.ZERO, -1.0, 6)
	U.cyl(_box, 0.014, 0.28, Vector3(0, 0.195, 0), steel, Vector3(PI / 2, 0, 0), -1.0, 8)
	U.bake(_box)


## At modeli: ön -Z. Bacaklar sırayla "b0".."b3" adlı düğümlerdir.
static func horse(n: Node3D, coat: int) -> void:
	var hide := U.mat([Color(0.3, 0.17, 0.09), Color(0.14, 0.09, 0.07), Color(0.45, 0.3, 0.17), Color(0.5, 0.48, 0.45)][coat % 4], 0.75)
	var mane := U.mat(Color(0.05, 0.04, 0.035), 0.9)
	var leather := U.mat(Color(0.25, 0.12, 0.06), 0.6)
	var trunk := U.node(n, Vector3(0, 1.12, 0))
	trunk.name = "govde"
	U.cyl(trunk, 0.27, 1.15, Vector3(0, 0, 0.05), hide, Vector3(PI / 2, 0, 0), 0.25, 12)
	U.sphere(trunk, 0.3, Vector3(0, 0.02, 0.6), hide)
	U.sphere(trunk, 0.27, Vector3(0, 0.02, -0.5), hide)
	U.cyl(trunk, 0.17, 0.75, Vector3(0, 0.36, -0.78), hide, Vector3(-0.65, 0, 0), 0.11, 10)      # boyun
	U.box(trunk, Vector3(0.06, 0.62, 0.14), Vector3(0, 0.45, -0.68), mane, Vector3(-0.65, 0, 0))
	U.box(trunk, Vector3(0.17, 0.2, 0.5), Vector3(0, 0.62, -1.16), hide, Vector3(0.5, 0, 0))
	U.box(trunk, Vector3(0.14, 0.13, 0.16), Vector3(0, 0.5, -1.38), hide, Vector3(0.5, 0, 0))
	for x: float in [-0.06, 0.06]:
		U.box(trunk, Vector3(0.04, 0.13, 0.04), Vector3(x, 0.8, -0.98), hide)
		U.sphere(trunk, 0.02, Vector3(x * 1.45, 0.66, -1.14), mane)
	U.cyl(trunk, 0.05, 0.65, Vector3(0, -0.1, 0.94), mane, Vector3(0.35, 0, 0), 0.09, 8)      # kuyruk
	U.box(trunk, Vector3(0.5, 0.05, 0.55), Vector3(0, 0.27, 0.02), leather)      # eyer
	U.box(trunk, Vector3(0.56, 0.4, 0.4), Vector3(0, 0.08, 0.02), U.mat(Color(0.4, 0.08, 0.07), 1.0))
	for i in 4:
		var leg := U.node(n, Vector3(0.15 if i % 2 else -0.15, 0.98, -0.5 if i < 2 else 0.58))
		leg.name = "b%d" % i
		U.cyl(leg, 0.075, 0.52, Vector3(0, -0.22, 0), hide, Vector3.ZERO, 0.1, 8)
		U.cyl(leg, 0.045, 0.48, Vector3(0, -0.66, 0), hide, Vector3.ZERO, 0.06, 8)
		U.cyl(leg, 0.065, 0.1, Vector3(0, -0.92, 0), mane, Vector3.ZERO, 0.055, 8)


## Dörtnala giden ya da duran atın bacakları.
static func run_horse(n: Node3D, stride: float, moving: bool) -> void:
	for i in 4:
		var leg := n.get_node("b%d" % i) as Node3D
		leg.rotation.x = sin(stride + [0.0, 0.7, PI, PI + 0.7][i]) * 0.62 if moving else 0.0
	(n.get_node("govde") as Node3D).position.y = 1.12 + (0.05 * sin(stride * 2.0) if moving else 0.0)


## Atından iner ya da yeniden biner.
func ride(on: bool) -> void:
	mounted = on
	if _horse != null:
		_horse.visible = on
		_torch.visible = on


## Zenginler: frak ve silindir şapka ya da kürk ve tüylü şapka.
func _dress_up(female: bool) -> void:
	var black := U.mat(Color(0.03, 0.03, 0.04), 0.35)
	var white := U.mat(Color(0.95, 0.94, 0.9), 0.6)
	var gold := U.mat(Color(0.88, 0.68, 0.25), 0.3, 0.85)
	if female:
		var plum := U.mat([Color(0.35, 0.08, 0.2), Color(0.08, 0.22, 0.3), Color(0.3, 0.22, 0.08)][look["hair"] % 3], 0.6)
		U.box(body, Vector3(0.42, 0.2, 0.3), Vector3(0, 0.45, 0), U.mat(Color(0.78, 0.7, 0.6), 1.0))      # kürk
		U.cyl(head, 0.22, 0.02, Vector3(0, 0.12, 0), plum)
		U.cyl(head, 0.13, 0.08, Vector3(0, 0.165, 0), plum)
		U.box(head, Vector3(0.02, 0.2, 0.09), Vector3(0.12, 0.25, 0.04), white, Vector3(-0.3, 0, -0.35))
		for i in 7:
			var a := lerpf(-1.1, 1.1, i / 6.0)
			U.sphere(body, 0.014, Vector3(sin(a) * 0.12, 0.44 - cos(a) * 0.05, -0.157), white)
	else:
		U.box(body, Vector3(0.38, 0.53, 0.235), Vector3(0, 0.265, 0.003), black)
		U.box(body, Vector3(0.13, 0.3, 0.02), Vector3(0, 0.36, -0.115), white)
		U.box(body, Vector3(0.09, 0.035, 0.03), Vector3(0, 0.5, -0.125), black)
		U.cyl(body, 0.008, 0.16, Vector3(0.07, 0.24, -0.125), gold, Vector3(0, 0, 1.1), -1.0, 6)
		U.cyl(head, 0.19, 0.016, Vector3(0, 0.115, 0), black)
		U.cyl(head, 0.125, 0.2, Vector3(0, 0.215, 0), black, Vector3.ZERO, 0.135)
		U.cyl(head, 0.128, 0.03, Vector3(0, 0.14, 0), U.mat(Color(0.4, 0.05, 0.08), 0.5))


# ---------------------------------------------------------------- hareket

## points: ebeveyn düğüme göre noktalar. Bitince done çağrılır.
func walk(points: Array, speed: float, done: Callable = Callable(), delay: float = 0.0) -> void:
	_path.assign(points)
	_speed = speed
	_done = done
	_delay = delay
	_sit_goal = 0.0


## Tren içinde vagonlar arasında yürür (noktalar: x, trenin burnundan uzaklık).
func walk_rail(train, from: Vector2, points: Array, speed: float, done: Callable = Callable()) -> void:
	if rail_train == null:
		rail_train = train
		rail_pos = from
	_rail_path.assign(points)
	_speed = speed
	_done = done
	_sit_goal = 0.0


## Merdivenden y yüksekliğine çıkar ya da iner.
func climb(y: float, done: Callable) -> void:
	_climb_to = y
	_done = done


## Koltuğuna geri döndüğünde.
func leave_rail() -> void:
	rail_train = null
	rail_y = 1.2
	_climb_to = 1.2
	_rail_path.clear()
	position = seat["pos"]
	rotation = Vector3.ZERO
	sit_down()


func get_up() -> void:
	duck_goal = false
	_sit_goal = 0.0


func sit_down() -> void:
	_sit_goal = 1.0


## Yatağa uzanır: başı arkaya gelir.
func lie_down() -> void:
	sleeping = true
	_heading = 0.0
	_fall = 0.001
	_fall_dir = 1.0
	_rising = false


func wake_up() -> void:
	_rising = true


## Tren içinde bir noktaya dönüp bakar (silah doğrultan hırsız).
func face_rail(point: Vector2) -> void:
	var d := point - rail_pos
	if d.length() > 0.05:
		_heading = atan2(-d.x, -d.y)


func stop() -> void:
	_path.clear()
	_rail_path.clear()
	_done = Callable()


## Vagonun ikinci katında mı?
func high() -> bool:
	return rail_y > 2.0 if rail_train != null else position.y > 2.6


func is_seated() -> bool:
	return _path.is_empty() and rail_train == null and _sit > 0.99 and _fall <= 0.0


func is_walking() -> bool:
	return not _path.is_empty() or not _rail_path.is_empty()


# ---------------------------------------------------------------- durumlar

func set_marker(text: String, color: Color = Color.WHITE) -> void:
	if text == "":
		if _marker != null:
			_marker.queue_free()
			_marker = null
		return
	if _marker == null:
		_marker = U.label(head, text, Vector3(0, 0.27 + crown, 0), 0.0035)
		_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.visibility_range_end = 11.0 if text != "KAÇAK" else 130.0      # uzaktakilerin işareti çizilmez
	_marker.pixel_size = 0.0035 if text != "KAÇAK" else 0.009
	_marker.text = text
	_marker.modulate = color


func draw_weapon() -> void:
	armed_now = true
	var hand: Node3D = _arms[1]
	var metal := U.mat(Color(0.12, 0.12, 0.13), 0.3, 0.8)
	U.box(hand, Vector3(0.05, 0.22, 0.07), Vector3(0, -0.62, 0), metal)
	U.box(hand, Vector3(0.05, 0.07, 0.13), Vector3(0, -0.53, 0.07), U.mat(Color(0.3, 0.18, 0.08)))
	set_marker("!", Color(1.0, 0.2, 0.15))


func put_cuffs() -> void:
	hands_up = false
	cuffed = true
	var steel := U.mat(Color(0.7, 0.72, 0.76), 0.3, 0.8)
	for arm: Node3D in _arms:
		U.box(arm, Vector3(0.1, 0.05, 0.11), Vector3(0, -0.46, 0), steel)


## Kurşun yer ve yere düşer. hurt: yaşıyor, sarılması gerek.
func fall(hurt: bool = false) -> void:
	stop()
	if mounted:
		ride(false)
	duck_goal = false
	_duck = 0.0
	if hurt:
		healed_status = status
	status = "wounded" if hurt else "down"
	armed_now = false
	hands_up = false
	if _fall > 0.0:            # zaten yerde yatan yaralı öldü
		set_marker("")
		return
	_fall = 0.001
	_rising = false
	_fall_dir = 1.0 if hurt or rail_train != null or _phase > PI else -1.0
	_from = position
	_to = position
	if _sit > 0.5 and not seat.is_empty():      # koltuktan koridora yuvarlanır
		var p: Vector3 = seat["pos"]
		_to = Vector3(signf(p.x) * 0.1, p.y, p.z - 0.45 if _fall_dir > 0.0 else p.z + 0.6)
	_sit_goal = 0.0
	set_marker("")


## Yarası sarıldı: kalkıp yerine oturur.
func recover() -> void:
	status = healed_status
	_rising = true


func muzzle() -> void:
	if _muzzle == null:
		_muzzle = U.node(_arms[1], Vector3(0, -0.76, 0))
		U.sphere(_muzzle, 0.06, Vector3.ZERO, U.glow(Color(1.0, 0.75, 0.25), 4.0))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.7, 0.3)
		light.light_energy = 2.0
		light.omni_range = 4.0
		_muzzle.add_child(light)
	_muzzle_time = 0.08
	shots += 1


## Hamal yükü: "komur" çuvalı ya da "koli"; boşsa yükü bırakır.
func carry(what: String) -> void:
	carrying = what != ""
	if _load != null:
		_load.queue_free()
		_load = null
	if carrying:
		_load = U.node(body, Vector3(0, 0.62, 0.24) if what == "komur" else Vector3(0, 0.26, -0.34))
		if what == "komur":
			var sack := U.sphere(_load, 0.24, Vector3.ZERO, U.mat(Color(0.3, 0.26, 0.2), 1.0))
			sack.scale = Vector3(1.2, 0.85, 0.9)
		else:
			U.box(_load, Vector3(0.44, 0.34, 0.36), Vector3.ZERO, U.mat(Color(0.63, 0.48, 0.3), 1.0))


## Binerken ve inerken elinde taşıdığı valiz.
func hold_case(on: bool) -> void:
	if _case != null:
		_case.queue_free()
		_case = null
	if on:
		_case = U.node(_arms[0], Vector3(-0.03, -0.72, 0))
		suitcase(_case, look.get("case", 0))


## Valiz modeli: uzunluğu z yönünde, altı y=-0.18'de.
static func suitcase(n: Node3D, kind: int) -> void:
	var color: Color = [Color(0.42, 0.23, 0.1), Color(0.2, 0.15, 0.12), Color(0.5, 0.36, 0.2), Color(0.24, 0.28, 0.2), Color(0.36, 0.12, 0.1)][kind % 5]
	var strap := U.mat(color.darkened(0.45), 0.7)
	var brass := U.mat(Color(0.8, 0.62, 0.25), 0.35, 0.8)
	U.box(n, Vector3(0.19, 0.36, 0.54), Vector3.ZERO, U.mat(color, 0.75))
	for z: float in [-0.17, 0.17]:
		U.box(n, Vector3(0.2, 0.37, 0.035), Vector3(0, 0, z), strap)
	for x: float in [-0.098, 0.098]:
		for z: float in [-0.17, 0.17]:
			U.box(n, Vector3(0.012, 0.05, 0.045), Vector3(x, 0.08, z), brass)
	U.box(n, Vector3(0.03, 0.03, 0.15), Vector3(0, 0.205, 0), strap)
	U.bake(n, [], false)


func show_loot(on: bool) -> void:
	has_loot = on
	if on and _sack == null:
		_sack = U.node(self, Vector3(0.3, 0.55, -0.15))
		var cloth := U.mat(Color(0.62, 0.5, 0.3), 1.0)
		U.sphere(_sack, 0.17, Vector3.ZERO, cloth)
		U.cyl(_sack, 0.05, 0.1, Vector3(0, 0.18, 0), cloth)
	elif not on and _sack != null:
		_sack.queue_free()
		_sack = null


# ---------------------------------------------------------------- internet: durum paketi

const MOVING := 1
const ARMED := 2
const HANDS := 4
const CUFFS := 8
const LOOT := 16
const FACING := 32
const DUCK := 64
const CASE := 128
const EAT := 256
const RIDE := 512
const SLEEP := 1024
const URGE := 2048
const WORK := 4096


## parent: vagonun kimliği, "" dünya. Trende yürüyenler (hırsız) raylı konumla gider.
func net_state(parent: String) -> Array:
	var bits := 0
	if led or (is_walking() and _delay <= 0.0 and _sit <= 0.0 and _fall <= 0.0) or (mounted and gallop > 0.3):
		bits |= MOVING
	for pair: Array in [[armed_now, ARMED], [hands_up, HANDS], [cuffed, CUFFS], [has_loot, LOOT], [facing_player, FACING],
			[duck_goal and duck_in <= 0.0, DUCK], [_case != null, CASE], [eating, EAT], [mounted, RIDE], [sleeping, SLEEP], [urge, URGE], [working, WORK]]:
		if pair[0]:
			bits |= pair[1]
	var load_kind := ""
	if carrying:
		load_kind = "komur" if _load.position.y > 0.5 else "koli"
	return [parent, position.snappedf(0.01), rotation.snappedf(0.01), rail_train != null, rail_pos.snappedf(0.01), snappedf(_heading, 0.01),
			bits, _sit_goal, snappedf(_fall, 0.05), _fall_dir, _marker.text if _marker != null else "",
			_marker.modulate if _marker != null else Color.WHITE, status, order.get("item", ""), load_kind, shots, snappedf(rail_y, 0.02),
			-1.0 if order.get("dark", false) else snappedf(order.get("time", 0.0), 5.0)]


func net_apply(s: Array, train) -> void:
	var fresh := not puppet
	puppet = true
	_net_pos = s[1]
	_net_turn = s[2]
	if s[3]:
		rail_train = train
		if rail_pos == Vector2.ZERO:
			rail_pos = s[4]
	else:
		rail_train = null
	_net_rail = s[4]
	_net_heading = s[5]
	var bits: int = s[6]
	_net_moving = bits & MOVING != 0
	if bits & ARMED != 0 and not armed_now:
		draw_weapon()
	armed_now = bits & ARMED != 0
	hands_up = bits & HANDS != 0
	if bits & CUFFS != 0 and not cuffed:
		put_cuffs()
	if (bits & LOOT != 0) != has_loot:
		show_loot(bits & LOOT != 0)
	facing_player = bits & FACING != 0
	duck_goal = bits & DUCK != 0
	eating = bits & EAT != 0
	sleeping = bits & SLEEP != 0
	urge = bits & URGE != 0
	if working != (bits & WORK != 0):
		working = bits & WORK != 0
	_net_lift = s[16]
	if (bits & RIDE != 0) != mounted:
		ride(bits & RIDE != 0)
	if (bits & CASE != 0) != (_case != null):
		hold_case(bits & CASE != 0)
	_sit_goal = s[7]
	_net_fall = s[8]
	_fall_dir = s[9]
	set_marker(s[10], s[11])
	status = s[12]
	_net_want(s[13], s[17])
	if s[14] != ("" if not carrying else ("komur" if _load.position.y > 0.5 else "koli")):
		carry(s[14])
	if fresh:
		shots = s[15]
		position = _net_pos
		rotation = _net_turn
		_sit = _sit_goal
		_fall = _net_fall
	elif s[15] != shots:
		muzzle()
		shots = s[15]


func _show_urge() -> void:
	if _urge != null:
		_urge.queue_free()
		_urge = null
	if urge:
		_urge = U.label(head, "TUVALET!", Vector3(0, 0.4 + crown, 0), 0.003, Vector3.ZERO, Color(1.0, 0.55, 0.3))
		_urge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_urge.visibility_range_end = 13.0


## Başının üstünde istediği şey ve altında küçükçe kalan süre. "" siler.
func show_want(item: String, seconds: float = 0.0) -> void:
	if _want != null:
		_want.queue_free()
		_want = null
		_clock = null
	if item == "":
		return
	_want = U.label(head, Goods.ITEMS[item]["name"], Vector3(0, 0.46 + crown, 0), 0.0034, Vector3.ZERO, Color(1.0, 0.86, 0.2))
	_want.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_want.visibility_range_end = 13.0
	_clock = U.label(head, "", Vector3(0, 0.36 + crown, 0), 0.0019)
	_clock.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_clock.visibility_range_end = 9.0
	_clock.reparent(_want)
	show_time(seconds)


## Kalan süre. Eksi: karanlıkta bekliyor.
func show_time(seconds: float) -> void:
	_want_time = seconds
	if _clock == null:
		return
	var t := ceili(seconds)
	var text := "%d:%02d" % [t / 60, t % 60] if seconds >= 0.0 else "ışık yok, yiyemiyor"
	if _clock.text != text:
		_clock.text = text
		_clock.modulate = Color(1.0, 0.45, 0.35) if seconds < 30.0 else Color(0.95, 0.95, 0.9)


func _net_want(item: String, seconds: float) -> void:
	if item != order.get("item", ""):
		order = {} if item == "" else {"item": item}
		show_want(item, seconds)
	elif item != "" and (absf(seconds - _want_time) > 3.0 or seconds < 0.0):
		show_time(seconds)
	if item != "":
		order["dark"] = seconds < 0.0


## Arkadaşın karakteri: trende (x, s) konumunda durur. what: elindeki.
func net_mate(train, at: Vector2, yaw: float, lift: float, moving: bool, seated: bool, down: bool, what: String, crouch: bool = false) -> void:
	puppet = true
	crouching = crouch
	if rail_train == null or rail_pos.distance_to(at) > 4.0:
		rail_pos = at
		_net_lift = lift
	rail_train = train
	_net_rail = at
	_net_heading = yaw
	_net_lift = lift
	_net_moving = moving
	_sit_goal = 1.0 if seated else 0.0
	_net_fall = 1.0 if down else 0.0
	_fall_dir = 1.0
	if what == holding:
		return
	holding = what
	carry(what if what in ["komur", "koli"] else "")
	armed_now = what == "silah"
	if _hold_node != null:
		_hold_node.queue_free()
		_hold_node = null
	if what == "silah":
		_hold_node = U.node(_arms[1])
		U.box(_hold_node, Vector3(0.05, 0.22, 0.07), Vector3(0, -0.62, 0), U.mat(Color(0.12, 0.12, 0.13), 0.3, 0.8))
	elif what == "tup":
		_hold_node = U.node(body, Vector3(0.1, 0.05, -0.25))
		U.cyl(_hold_node, 0.075, 0.42, Vector3(0, 0.2, 0), U.mat(Color(0.8, 0.06, 0.04), 0.35))
	elif what == "yardim":
		_hold_node = U.node(body, Vector3(0, 0.1, -0.36))
		Goods.make(_hold_node, "ilkyardim", Vector3.ZERO)
		carrying = true
	elif what == "valiz":
		_hold_node = U.node(body, Vector3(0.3, -0.1, -0.05))
		suitcase(_hold_node, 0)
	elif what == "paspas":
		_hold_node = U.node(body, Vector3(0.2, -0.75, -0.3))
		load("res://scripts/train_builder.gd").mop_model(_hold_node)
	elif what == "tepsi":
		_hold_node = U.node(body, Vector3(0, 0.12, -0.38))
		U.box(_hold_node, Vector3(0.36, 0.015, 0.22), Vector3.ZERO, U.mat(Color(0.75, 0.76, 0.8), 0.3, 0.8))
		carrying = true


## Kukla: gelen konuma yumuşakça gider, duruşunu kendi canlandırır.
func _follow(delta: float) -> void:
	var k := minf(delta * 11.0, 1.0)
	if _net_moving:
		_stride += delta * 8.5
	_sit = move_toward(_sit, _sit_goal, delta * 2.4)
	_fall = move_toward(_fall, _net_fall, delta * 2.0)
	if rail_train != null:
		rail_pos = rail_pos.lerp(_net_rail, k)
		_heading = lerp_angle(_heading, _net_heading, k)
		var lean := _tilt()
		global_transform = rail_train.walker_transform(rail_pos.x, rail_pos.y, _net_lift) \
				* Transform3D(Basis(Vector3.UP, _heading), Vector3(0, 0.13 * lean, 0)) \
				* Transform3D(Basis(Vector3.RIGHT, _fall_dir * PI / 2.0 * lean).scaled(Vector3.ONE * tall), Vector3.ZERO)
	else:
		position = _net_pos if position.distance_to(_net_pos) > 4.0 else position.lerp(_net_pos, k)
		rotation.x = lerp_angle(rotation.x, _net_turn.x, k)
		rotation.y = lerp_angle(rotation.y, _net_turn.y, k)
	if _marker != null:
		_marker.visible = not facing_player
	_pose(_net_moving)


# ---------------------------------------------------------------- her kare

func _process(delta: float) -> void:
	_time += delta
	var moving := false
	_muzzle_time -= delta
	if _muzzle != null:
		_muzzle.visible = _muzzle_time > 0.0
	_update_duck(delta)
	if puppet:
		if _clock != null and _want_time > 0.0:      # arada süreyi kendi sayar
			show_time(maxf(_want_time - delta, 0.0))
		_follow(delta)
		return
	if _fall > 0.0:
		_sit = move_toward(_sit, 0.0, delta * 3.0)
		_fall = clampf(_fall + delta * (-0.9 if _rising else 1.5), 0.0, 1.0)
		var k := _tilt()
		if rail_train == null:
			position = _from.lerp(_to, smoothstep(0.0, 0.6, _fall)) + Vector3(0, 0.13 * k, 0)
			rotation = Vector3(_fall_dir * PI / 2.0 * k, lerp_angle(rotation.y, 0.0, minf(delta * 6.0, 1.0)) if _to != _from else rotation.y, 0)
		if _rising and _fall <= 0.0:
			_rising = false
			if rail_train == null:      # yataktan kalkanı beds.gd yürütür
				position = _from
				rotation = Vector3.ZERO
				sit_down()
	elif led:
		moving = true
		_stride += delta * 8.5
	elif _delay > 0.0:
		_delay -= delta
	elif rail_train != null and _climb_to != rail_y:
		moving = true
		_stride += delta * 5.0
		rail_y = move_toward(rail_y, _climb_to, delta * 1.3)
		if rail_y == _climb_to:
			_finish()
	elif not _path.is_empty() or not _rail_path.is_empty():
		if _sit > 0.0:
			_sit = move_toward(_sit, 0.0, delta * 2.2)   # önce ayağa kalk
		else:
			moving = true
			if rail_train != null:
				_advance_rail(delta)
			else:
				_advance(delta)
	else:
		_sit = move_toward(_sit, _sit_goal, delta * 1.8)
		if _sit_goal > 0.5 and rail_train == null and not armed_now and not hands_up:
			rotation.y = lerp_angle(rotation.y, 0.0, minf(delta * 8.0, 1.0))
	if mounted and gallop > 0.3:
		moving = true
		_stride += delta * (4.0 + gallop)
	if rail_train != null:
		var xf: Transform3D = rail_train.walker_transform(rail_pos.x + (0.0 if look.has("job") else rail_train.dodge(rail_pos)), rail_pos.y, rail_y)
		var lean := _tilt()
		global_transform = xf * Transform3D(Basis(Vector3.UP, _heading), Vector3(0, 0.13 * lean, 0)) \
				* Transform3D(Basis(Vector3.RIGHT, _fall_dir * PI / 2.0 * lean).scaled(Vector3.ONE * tall), Vector3.ZERO)
	if _marker != null:
		_marker.visible = not facing_player
	_pose(moving)


## Düşüş: önce dizler çözülür, sonra hızlanarak yere çarpar ve hafifçe seker.
func _tilt() -> float:
	if _fall <= 0.0:
		return 0.0
	if _rising:
		return smoothstep(0.0, 1.0, _fall)
	if _fall < 0.7:
		return pow(_fall / 0.7, 2.2)
	return 1.0 - 0.07 * sin((_fall - 0.7) / 0.3 * PI)


func _update_duck(delta: float) -> void:
	_crouch = move_toward(_crouch, 1.0 if crouching and _sit < 0.1 else 0.0, delta * 5.0)
	duck_in = maxf(duck_in - delta, 0.0)
	if duck_in <= 0.0:
		_duck = move_toward(_duck, 1.0 if duck_goal and _fall <= 0.0 else 0.0, delta * 2.4)


func _finish() -> void:
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call()


func _advance(delta: float) -> void:
	var d := _path[0] - position
	var step := _speed * delta
	rotation.x = 0.0
	rotation.z = 0.0
	if Vector2(d.x, d.z).length() > 0.03:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(delta * 12.0, 1.0))
	_stride += delta * _speed * 4.5
	if d.length() > step:
		position += d.normalized() * step
		return
	position = _path[0]
	_path.remove_at(0)
	if _path.is_empty():
		_finish()


func _advance_rail(delta: float) -> void:
	var d := _rail_path[0] - rail_pos
	var step := _speed * delta
	if d.length() > 0.03:
		_heading = lerp_angle(_heading, atan2(-d.x, -d.y), minf(delta * 12.0, 1.0))
	_stride += delta * _speed * 4.5
	if d.length() > step:
		rail_pos += d.normalized() * step
		return
	rail_pos = _rail_path[0]
	_rail_path.remove_at(0)
	if _rail_path.is_empty():
		_finish()


## Kıpırdamadan oturan ya da bekleyenin gövdesi, kolları ve bacakları tek mesh'e toplanır.
func _freeze(pose: String) -> void:
	_frozen = pose
	body.rotation = Vector3.ZERO
	if not _statues.has(pose):
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var index := PackedInt32Array()
		var paint: Material = null
		_limbs.clear()
		var parts: Array = [body, _arms[0], _arms[1]]
		for leg: Array in _legs:
			parts.append_array(leg)
		for part: Node3D in parts:
			var xf := part.transform
			var up: Node = part.get_parent()
			while up != self:
				xf = up.transform * xf
				up = up.get_parent()
			for mi in part.get_children():
				if not mi is MeshInstance3D or not mi.mesh is ArrayMesh or not mi.material_override is StandardMaterial3D or not mi.material_override.vertex_color_use_as_albedo or mi.material_override.metallic > 0.3:
					continue
				var a: Array = mi.mesh.surface_get_arrays(0)
				var base := verts.size()
				var at: Transform3D = xf * mi.transform
				verts.append_array(at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
				normals.append_array(Transform3D(at.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
				colors.append_array(a[Mesh.ARRAY_COLOR])
				for i: int in a[Mesh.ARRAY_INDEX]:
					index.append(base + i)
				paint = mi.material_override
				_limbs.append(mi)
		if verts.is_empty():
			return
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = verts
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var statue := MeshInstance3D.new()
		statue.mesh = mesh
		statue.material_override = paint
		add_child(statue)
		_statues[pose] = statue
	_statues[pose].visible = true
	for limb: MeshInstance3D in _limbs:
		limb.visible = false


func _thaw() -> void:
	_still = 0
	if _frozen == "":
		return
	if _statues.has(_frozen):
		_statues[_frozen].visible = false
	_frozen = ""
	for limb: MeshInstance3D in _limbs:
		limb.visible = true


func _pose_work() -> void:
	match look.get("job", ""):
		"temizlik":      # paspası öne arkaya sürer
			var push := sin(_time * 4.5)
			_tool.rotation = Vector3(0.5 + 0.22 * push, 0, 0.15 * sin(_time * 2.2))
			for i in 2:
				(_arms[i] as Node3D).rotation = Vector3(0.95 + 0.3 * push, 0, 0.35 if i == 0 else -0.1)
		"teknik":      # anahtarı çevirir
			var turn := sin(_time * 7.0)
			_tool.rotation.z = 0.6 * turn
			(_arms[0] as Node3D).rotation = Vector3(1.15, 0, 0.3)
			(_arms[1] as Node3D).rotation = Vector3(1.3 + 0.2 * turn, 0, -0.15)
		_:
			for i in 2:
				(_arms[i] as Node3D).rotation = Vector3(1.1 + 0.05 * sin(_time * 3.0), 0, 0.3 if i == 0 else -0.3)


func _pose(moving: bool) -> void:
	var calm := not moving and _fall <= 0.0 and _duck <= 0.0 and _crouch <= 0.0 and order.is_empty() and not eating and not armed_now \
			and not hands_up and not cuffed and not carrying and _rifle == null and _tool == null and (_sit >= 1.0 or _sit <= 0.0) and holding == ""
	if not calm:
		_thaw()
	elif _still < 3:
		_still += 1
	else:
		if _frozen == "":
			_freeze("otur" if _sit > 0.5 else "ayakta")
		head.rotation.x = 0.0
		head.rotation.y = 0.0 if facing_player else sin(_time * 0.35 + _phase) * sin(_time * 0.13 + _phase * 2.0) * 1.1
		return
	var swing := sin(_stride) * 0.55 if moving else 0.0
	var hip := lerpf(STAND_HIP, SIT_HIP, _sit) - 0.85 * (1.0 - cos(swing))   # ayaklar yerde kalsın
	if _crouch > 0.0:
		hip = lerpf(hip, 0.52, _crouch)
	if _duck > 0.0:      # koltuğun önüne çömelir, başını kollarının arasına alır
		hip = lerpf(hip, 0.3, _duck)
	body.position = Vector3(0, hip, -0.34 * _duck)
	for i in 2:
		var dir := 1.0 if i == 0 else -1.0
		var thigh: Node3D = _legs[i][0]
		var shin: Node3D = _legs[i][1]
		thigh.position = Vector3(0.09 * (-1.0 if i == 0 else 1.0), hip, -0.34 * _duck)
		thigh.rotation.z = 0.0
		thigh.rotation.x = _sit * PI / 2.0 + swing * dir
		var bend := maxf(0.0, cos(_stride) * dir) * 0.7 if moving else 0.0
		shin.rotation.x = -_sit * PI / 2.0 - bend
		var arm: Node3D = _arms[i]
		arm.rotation = Vector3(lerpf(0.0, 0.55, _sit) - swing * dir * 0.8, 0, 0)

	if _fall > 0.0:      # bacaklar çözülür, kollar yana açılır
		var k := _tilt()
		var bend := sin(minf(_fall / 0.7, 1.0) * PI) * 0.7
		(_legs[0][0] as Node3D).rotation.x += bend * 0.6 + 0.22 * k
		(_legs[0][1] as Node3D).rotation.x -= bend + 0.35 * k
		(_legs[1][0] as Node3D).rotation.x += bend * 0.4
		(_legs[1][1] as Node3D).rotation.x -= bend * 0.8
		if sleeping:      # sırtüstü, kollar iki yanda
			for limb: Array in _legs:
				(limb[0] as Node3D).rotation.x = 0.0
				(limb[1] as Node3D).rotation.x = 0.0
			(_arms[0] as Node3D).rotation = Vector3(0.12, 0, -0.08) * k
			(_arms[1] as Node3D).rotation = Vector3(0.12, 0, 0.08) * k
		elif status == "wounded":      # yarasını tutar
			(_arms[0] as Node3D).rotation = Vector3(0.95, 0, 0.5) * k
			(_arms[1] as Node3D).rotation = Vector3(0.9 + sin(_time * 2.2) * 0.06, 0, -0.5) * k
		else:
			(_arms[0] as Node3D).rotation = Vector3(-0.1 * _fall_dir, 0, -1.15 * k)
			(_arms[1] as Node3D).rotation = Vector3(-0.1 * _fall_dir, 0, 1.5 * k)
	elif carrying:
		for i in 2:
			(_arms[i] as Node3D).rotation = Vector3(1.35, 0, 0)
	elif _rifle != null:
		(_arms[0] as Node3D).rotation = Vector3(1.0, 0, 0.35)
		(_arms[1] as Node3D).rotation = Vector3(0.7, 0, -0.45)
	elif armed_now:
		(_arms[1] as Node3D).rotation = Vector3(PI / 2.0, 0, 0)
	elif cuffed:       # bilekler önde birleşik
		for i in 2:
			(_arms[i] as Node3D).rotation = Vector3(0.75, 0, (0.42 if i == 0 else -0.42))
	elif hands_up:
		for i in 2:
			(_arms[i] as Node3D).rotation = Vector3(2.9, 0, (-0.25 if i == 0 else 0.25))
	elif eating and _sit > 0.9:      # çatalı ağzına götürür
		var bite := maxf(sin(_time * 1.9 + _phase), 0.0)
		(_arms[1] as Node3D).rotation = Vector3(0.95 + 1.25 * bite, 0, -0.3 * bite)
		(_arms[0] as Node3D).rotation = Vector3(0.85, 0, 0.15)
	elif working:
		_pose_work()
	elif _tool != null and look["job"] == "temizlik":      # paspas elinde yürür
		_tool.rotation = Vector3.ZERO
		(_arms[1] as Node3D).rotation = Vector3(0.75, 0, 0.0)
	elif _box != null:      # çanta elinde
		(_arms[0] as Node3D).rotation = Vector3(0.0, 0, -0.06)
	elif not order.is_empty() and _sit > 0.9:
		(_arms[1] as Node3D).rotation = Vector3(2.85, 0, 0.25 + sin(_time * 7.0 + _phase) * 0.3)

	if _crouch > 0.0 and _fall <= 0.0:
		for i in 2:
			(_legs[i][0] as Node3D).rotation.x += 1.25 * _crouch
			(_legs[i][1] as Node3D).rotation.x -= 1.95 * _crouch
	if mounted:      # eyerde: bacaklar iki yana açık
		run_horse(_horse, _stride, moving)
		var lift := 1.47 + (0.06 * sin(_stride * 2.0) if moving else 0.0)
		body.position = Vector3(0, lift, 0.02)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var thigh: Node3D = _legs[i][0]
			thigh.position = Vector3(0.12 * side, lift, 0.02)
			thigh.rotation = Vector3(0.95, 0, 0.42 * side)
			(_legs[i][1] as Node3D).rotation.x = -0.95
	if _duck > 0.0:
		for i in 2:
			(_legs[i][0] as Node3D).rotation.x = lerpf((_legs[i][0] as Node3D).rotation.x, 1.35, _duck)
			(_legs[i][1] as Node3D).rotation.x = lerpf((_legs[i][1] as Node3D).rotation.x, -2.75, _duck)
			(_arms[i] as Node3D).rotation = (_arms[i] as Node3D).rotation.lerp(Vector3(2.5, 0, 0.45 if i == 0 else -0.45), _duck)
	body.rotation.z = sin(_time * 6.0 + _phase) * 0.014 * train_rock * _sit
	body.rotation.x = -0.35 * sin(minf(_fall / 0.7, 1.0) * PI) if _fall > 0.0 else 0.0
	body.rotation.x -= 0.95 * _duck + 0.45 * _crouch
	head.rotation.x = -0.4 * _duck if _duck > 0.0 else sin(_time * 1.3) * 0.12 if status == "wounded" else 0.0
	if moving or facing_player or armed_now or hands_up or cuffed or _fall > 0.0:
		head.rotation.y = 0.0
	else:
		head.rotation.y = sin(_time * 0.35 + _phase) * sin(_time * 0.13 + _phase * 2.0) * 1.1
