extends Node3D
## Akşam: eve gelirsin, aileni dinlersin ve keseyi paylaştırırsın.

const U = preload("res://scripts/util.gd")
const UI = preload("res://scripts/ui.gd")
const Data = preload("res://scripts/data.gd")
const Passenger = preload("res://scripts/passenger.gd")

const EYE := 1.55
const BODY := 0.22
const REACH := 2.4

const LOOKS := {
	"emine": {"female": true, "hair": 1, "mustache": false, "beard": false, "glasses": false, "skin": 0, "shirt": 4, "pants": 1},
	"elif": {"female": true, "hair": 0, "mustache": false, "beard": false, "glasses": false, "skin": 3, "shirt": 1, "pants": 0},
	"zehra": {"female": true, "hair": 2, "mustache": false, "beard": false, "glasses": false, "skin": 3, "shirt": 0, "pants": 1},
	"hatice": {"female": true, "hair": 3, "mustache": false, "beard": false, "glasses": true, "skin": 1, "shirt": 6, "pants": 2},
}
# [konum, bakış açısı, oturuyor mu, boy]
const PLACES := {
	"emine": [Vector3(-1.9, 0, -1.5), PI * 1.22, false, 0.98],
	"elif": [Vector3(2.45, 0, -0.5), PI * 0.5, true, 0.8],
	"zehra": [Vector3(0.9, 0, -1.4), PI * 0.92, false, 0.62],
	"hatice": [Vector3(-2.35, 0, 0.7), PI * 1.5, true, 0.92],
}

signal finished(over: String)

var state
var screens
var month := 1
var date_text := ""
var pos := Vector2(0.0, 2.1)     # x, z
var yaw := 0.0
var pitch := -0.18
var prompt := ""
var target: Dictionary = {}
var click_blocked := false
var done := false
var guest := false               # arkadaşının evine gelen: deftere yalnız bakar
var net = null
var chosen: Array = []           # defterde işaretlenenler
var mates := {}                  # ağ numarası -> evdeki öteki makinist
var moving := false
var _refresh_page := Callable()

var _camera: Camera3D
var _people: Dictionary = {}
var _interactables: Array = []
var _blocks: Array[Rect2] = []
var _prompt: Label
var _info: Label
var _speech: Label
var _bubble_time := 0.0
var _talks := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	Passenger.train_rock = 0.0
	var data: Dictionary = Data.DAYS[clampi(state.day - 1, 0, Data.DAYS.size() - 1)]
	month = data["date"][1]
	date_text = Data.date_text(data["date"])
	_build_room()
	_place_family()
	_build_hud()
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_camera.near = 0.05
	add_child(_camera)
	_camera.current = true
	_update_camera()


func _build_room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.6)
	env.ambient_light_energy = 0.42
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var plank := U.mat(Color(0.34, 0.22, 0.12), 0.9)
	var wall := U.mat(Color(0.78, 0.7, 0.55), 1.0)
	var wood := U.mat(Color(0.42, 0.25, 0.12), 0.7)
	var dark := U.mat(Color(0.2, 0.12, 0.06), 0.7)
	U.box(self, Vector3(7.0, 0.1, 6.0), Vector3(0, -0.05, 0), plank)
	for i in 12:
		U.box(self, Vector3(0.015, 0.004, 6.0), Vector3(-3.3 + i * 0.6, 0.003, 0), dark)
	U.box(self, Vector3(7.0, 2.8, 0.1), Vector3(0, 1.4, -3.05), wall)
	U.box(self, Vector3(7.0, 2.8, 0.1), Vector3(0, 1.4, 3.05), wall)
	U.box(self, Vector3(0.1, 2.8, 6.0), Vector3(-3.55, 1.4, 0), wall)
	U.box(self, Vector3(0.1, 2.8, 6.0), Vector3(3.55, 1.4, 0), wall)
	U.box(self, Vector3(7.0, 0.1, 6.0), Vector3(0, 2.85, 0), U.mat(Color(0.4, 0.28, 0.16), 1.0))
	for z: float in [-2.0, 0.0, 2.0]:
		U.box(self, Vector3(7.0, 0.14, 0.16), Vector3(0, 2.74, z), dark)
	# Pencere
	U.box(self, Vector3(1.4, 1.1, 0.04), Vector3(0.3, 1.6, -2.98), U.glow(Color(0.08, 0.12, 0.28), 1.0))
	U.sphere(self, 0.09, Vector3(0.75, 1.95, -2.97), U.glow(Color(0.9, 0.92, 0.8), 1.2))
	for x: float in [-0.4, 0.3, 1.0]:
		U.box(self, Vector3(0.07, 1.16, 0.07), Vector3(x, 1.6, -2.96), wood)
	for y: float in [1.03, 1.6, 2.17]:
		U.box(self, Vector3(1.47, 0.07, 0.07), Vector3(0.3, y, -2.96), wood)
	for x: float in [-0.62, 1.22]:
		U.box(self, Vector3(0.34, 1.3, 0.06), Vector3(x, 1.55, -2.93), U.mat(Color(0.55, 0.12, 0.1), 1.0))
	# Kapı
	U.box(self, Vector3(1.0, 2.05, 0.06), Vector3(1.6, 1.02, 2.98), wood)
	U.sphere(self, 0.04, Vector3(1.25, 1.0, 2.93), U.mat(Color(0.8, 0.6, 0.2), 0.3, 0.8))

	# Soba
	var iron := U.mat(Color(0.08, 0.08, 0.09), 0.5, 0.5)
	U.cyl(self, 0.32, 0.7, Vector3(-2.7, 0.48, -2.3), iron)
	U.cyl(self, 0.36, 0.06, Vector3(-2.7, 0.86, -2.3), iron)
	U.cyl(self, 0.09, 1.9, Vector3(-2.7, 1.85, -2.3), iron)
	for x: float in [-0.2, 0.2]:
		U.box(self, Vector3(0.06, 0.14, 0.45), Vector3(-2.7 + x, 0.07, -2.3), iron)
	var heated: bool = state.cold == 0
	if heated:
		U.box(self, Vector3(0.22, 0.14, 0.04), Vector3(-2.7, 0.42, -1.97), U.glow(Color(1.0, 0.45, 0.08), 2.0))
		var fire := OmniLight3D.new()
		fire.position = Vector3(-2.6, 0.6, -1.7)
		fire.light_color = Color(1.0, 0.55, 0.2)
		fire.light_energy = 1.2
		fire.omni_range = 4.0
		add_child(fire)
	_blocks.append(Rect2(-3.5, -3.0, 1.25, 1.15))

	# Masa, hesap defteri ve gaz lambası
	U.box(self, Vector3(1.3, 0.06, 0.85), Vector3(0, 0.76, 0.1), wood)
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.23, 0.43]:
			U.box(self, Vector3(0.08, 0.74, 0.08), Vector3(x, 0.37, z), dark)
	U.box(self, Vector3(0.34, 0.05, 0.26), Vector3(0.18, 0.815, 0.22), U.mat(Color(0.35, 0.06, 0.05), 0.6), Vector3(0, 0.15, 0))
	U.box(self, Vector3(0.3, 0.012, 0.22), Vector3(0.18, 0.846, 0.22), U.mat(Color(0.93, 0.88, 0.74)), Vector3(0, 0.15, 0))
	U.label(self, "HESAP DEFTERİ", Vector3(0.18, 0.95, 0.24), 0.0018)
	_interactables.append({"point": Vector3(0.18, 0.84, 0.22), "radius": 0.34, "kind": "ledger"})
	U.cyl(self, 0.08, 0.1, Vector3(-0.35, 0.84, 0.0), U.mat(Color(0.75, 0.55, 0.2), 0.3, 0.8))
	U.cyl(self, 0.05, 0.16, Vector3(-0.35, 0.97, 0.0), U.glow(Color(1.0, 0.82, 0.45), 1.6), Vector3.ZERO, 0.03)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.35, 1.35, 0.1)
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.1
	lamp.omni_range = 6.0
	lamp.shadow_enabled = true
	add_child(lamp)
	_blocks.append(Rect2(-0.7, -0.35, 1.4, 0.9))

	# Sedir, sandalye, kilim, duvar süsü
	var red := U.mat(Color(0.5, 0.1, 0.1), 1.0)
	U.box(self, Vector3(0.8, 0.4, 2.2), Vector3(3.05, 0.2, -0.5), wood)
	U.box(self, Vector3(0.8, 0.08, 2.2), Vector3(3.05, 0.43, -0.5), red)
	for z: float in [-1.35, -0.5, 0.35]:
		U.box(self, Vector3(0.18, 0.4, 0.72), Vector3(3.38, 0.66, z), U.mat(Color(0.85, 0.7, 0.45), 1.0))
	_blocks.append(Rect2(2.55, -1.65, 1.0, 2.3))
	U.box(self, Vector3(0.5, 0.06, 0.5), Vector3(-2.45, 0.46, 0.7), wood)
	U.box(self, Vector3(0.07, 0.7, 0.5), Vector3(-2.72, 0.8, 0.7), wood)
	for x: float in [-2.66, -2.24]:
		for z: float in [0.49, 0.91]:
			U.box(self, Vector3(0.06, 0.46, 0.06), Vector3(x, 0.23, z), dark)
	_blocks.append(Rect2(-2.85, 0.4, 0.7, 0.6))
	U.box(self, Vector3(2.6, 0.01, 1.9), Vector3(0.2, 0.008, -0.2), red)
	U.box(self, Vector3(2.2, 0.012, 1.5), Vector3(0.2, 0.009, -0.2), U.mat(Color(0.12, 0.2, 0.35), 1.0))
	U.box(self, Vector3(1.0, 0.012, 0.6), Vector3(0.2, 0.011, -0.2), U.mat(Color(0.8, 0.65, 0.3), 1.0))
	U.box(self, Vector3(0.04, 0.55, 0.75), Vector3(-3.48, 1.7, -0.5), dark)
	U.box(self, Vector3(0.02, 0.43, 0.63), Vector3(-3.46, 1.7, -0.5), U.mat(Color(0.7, 0.64, 0.5)))


func _place_family() -> void:
	for member: Dictionary in state.family:
		var id: String = member["id"]
		var place: Array = PLACES[id]
		var person := Passenger.new()
		add_child(person)
		person.setup(_rng, place[2], LOOKS[id])
		person.position = place[0]
		person.scale = Vector3.ONE * float(place[3])
		person.rotation.y = place[1]
		person.facing_player = true
		person._sit_goal = person._sit
		person._pose(false)            # kafa düz dursun
		person.set_process(false)      # evde sabit dururlar
		_people[id] = person
		var tag := "%s  (%s)" % [member["name"], member["role"]]
		if member["sick"] > 0:
			tag += "  —  HASTA"
		person.set_marker(tag, Color(1.0, 0.6, 0.5) if member["sick"] > 0 else Color(1, 0.95, 0.85))
		person._marker.pixel_size = 0.0024
		_interactables.append({"point": person.head.global_position, "radius": 0.34, "kind": "family", "member": member})


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_info = UI.label(root, "", 20)
	_info.position = Vector2(20, 16)
	_info.add_theme_constant_override("outline_size", 8)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt = UI.label(root, "", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 0.5
	_prompt.anchor_bottom = 0.5
	_prompt.offset_left = -350
	_prompt.offset_right = 350
	_prompt.offset_top = 34
	_prompt.offset_bottom = 90
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_speech = UI.label(root, "", 23, Color(1.0, 0.93, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_speech.anchor_left = 0.5
	_speech.anchor_right = 0.5
	_speech.anchor_top = 1.0
	_speech.anchor_bottom = 1.0
	_speech.offset_left = -440
	_speech.offset_right = 440
	_speech.offset_top = -100
	_speech.offset_bottom = -30
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.add_theme_constant_override("outline_size", 10)
	_speech.add_theme_color_override("font_outline_color", Color.BLACK)
	var dot := UI.label(root, "•", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 0.5
	dot.anchor_bottom = 0.5
	dot.offset_left = -10
	dot.offset_right = 10
	dot.offset_top = -16
	dot.offset_bottom = 14


func _unhandled_input(event: InputEvent) -> void:
	if done or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		yaw = wrapf(yaw - event.relative.x * 0.0025, -PI, PI)
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.3, 1.3)


func can_stand(p: Vector2) -> bool:
	if absf(p.x) > 3.25 or absf(p.y) > 2.75:
		return false
	var body := Rect2(p - Vector2(BODY, BODY), Vector2(BODY, BODY) * 2.0)
	for block in _blocks:
		if block.intersects(body):
			return false
	return true


func _update_camera() -> void:
	_camera.position = Vector3(pos.x, EYE, pos.y)
	_camera.rotation = Vector3(pitch, yaw, 0)


## Evdeki arkadaşın yeri.
func place_mate(id: int, nick: String, at: Vector3, walking: bool) -> void:
	if not mates.has(id):
		var n := mates.size()
		var person := Passenger.new()
		add_child(person)
		person.setup(_rng, false, {"female": false, "hair": n % 4, "mustache": n % 2 == 0, "beard": n % 3 == 2, "glasses": n % 4 == 3,
				"skin": n % 4, "shirt": [1, 2, 3, 4, 6, 7][n % 6], "pants": 2})
		person.puppet = true
		person.position = Vector3(at.x, 0, at.y)
		person.set_marker(nick, Color(1.0, 0.93, 0.6))
		mates[id] = person
	mates[id]._net_pos = Vector3(at.x, 0, at.y)
	mates[id]._net_turn = Vector3(0, at.z, 0)
	mates[id]._net_moving = walking


func drop_mate(id: int) -> void:
	if mates.has(id):
		mates[id].queue_free()
		mates.erase(id)


## Defterde işaretler değişti (oda sahibinden geldi).
func show_chosen(list: Array) -> void:
	chosen = list
	if _refresh_page.is_valid() and screens.kind == "budget":
		_refresh_page.call()


func _process(delta: float) -> void:
	moving = false
	if done or (screens != null and screens.is_open):
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	moving = input != Vector2.ZERO
	if input != Vector2.ZERO:
		var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw) * 2.6 * minf(delta, 0.05)
		if can_stand(Vector2(pos.x + dir.x, pos.y)):
			pos.x += dir.x
		if can_stand(Vector2(pos.x, pos.y + dir.z)):
			pos.y += dir.z
	_update_camera()
	_find_target()
	if click_blocked and not Input.is_action_pressed("primary"):
		click_blocked = false
	var click := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not click_blocked \
			and Input.is_action_just_pressed("primary")
	if Input.is_action_just_pressed("interact") or click:
		use_target()
	_info.text = "Evin — %s, sabaha karşı\nKesede: %d kr\nAileni dinle, sonra masadaki hesap defterini aç." % [date_text, state.money]
	_prompt.text = prompt
	_bubble_time -= delta
	if _bubble_time <= 0.0:
		_speech.text = ""


func _find_target() -> void:
	target = {}
	prompt = ""
	var origin := _camera.global_position
	var dir := -_camera.global_basis.z
	var best := INF
	for it: Dictionary in _interactables:
		var p: Vector3 = it["point"]
		var t := (p - origin).dot(dir)
		if t < 0.1 or t > REACH:
			continue
		var miss := (origin + dir * t).distance_to(p)
		if miss > float(it["radius"]):
			continue
		var score := miss / float(it["radius"]) + t * 0.2
		if score < best:
			best = score
			target = it
	if target.is_empty():
		return
	if target["kind"] == "ledger":
		prompt = "[E] Hesap defterini aç" if not guest else "[E] Hesap defterine bak"
	else:
		prompt = "[E] %s ile konuş" % target["member"]["name"]


func use_target() -> void:
	if target.is_empty():
		return
	if target["kind"] == "ledger":
		open_ledger()
	else:
		talk(target["member"])


func line_for(member: Dictionary) -> String:
	var id: String = member["id"]
	var wish := ""
	for item: Dictionary in state.expenses(month):
		if item["kind"] == "istek" and item["member"] == id:
			wish = item["label"].get_slice(" (", 0)
	if member["sick"] > 0:
		return {"emine": "Başım çatlıyor bey... ilaç alabilsek.", "elif": "Babacığım, üşüyorum...",
				"zehra": "Boğazım acıyor baba.", "hatice": "Öksürükten uyuyamadım evladım."}[id]
	var options: Array = []
	if state.hunger > 0:
		options.append({"emine": "Evde bir lokma ekmek kalmadı bey.", "elif": "Karnım aç baba.",
				"zehra": "Ekmek yok mu baba?", "hatice": "Ben yemesem de olur, çocuklar doysun."}[id])
	if state.cold > 0:
		options.append("Soba yanmıyor, çocuklar titriyor.")
	if id == "emine" and state.rent_missed > 0:
		options.append("Ev sahibi yine geldi. Kirayı vermezsek çıkaracak.")
	if wish != "":
		options.append("Bir şey isteyecektim... %s alabilir miyiz?" % wish.to_lower())
	options.append_array({
		"emine": ["Hoş geldin bey. Sağ salim geldin ya, şükür.", "Çarşıda her şey ateş pahası.",
				"Komşunun oğlundan yine mektup gelmemiş."],
		"elif": ["Baba, bugün okulda harita çizdik.", "Trende casus yakaladın mı?"],
		"zehra": ["Baba! Düdük çaldın mı bugün?", "Ben de makinist olacağım."],
		"hatice": ["Bizim zamanımızda böyle harp görmedik.", "Kemiklerim sızlıyor, kar gelecek."],
	}[id])
	var index: int = _talks.get(id, 0)
	_talks[id] = index + 1
	return options[index % options.size()]


func talk(member: Dictionary) -> void:
	_speech.text = "%s: “%s”" % [member["name"], line_for(member)]
	_bubble_time = 4.5


# ---------------------------------------------------------------- bütçe

func open_ledger() -> void:
	var list: Array = state.expenses(month)
	# Para yettiğince önce zorunlu olanlar işaretli gelir. Arkadaş, oda sahibinin işaretlerini görür.
	if not guest and chosen.is_empty():
		var left: int = state.money
		for kind: String in ["yiyecek", "kira", "ilac", "yakacak", "fatura", "istek"]:
			for item: Dictionary in list:
				if item["kind"] == kind and item["cost"] <= left:
					chosen.append(item["id"])
					left -= item["cost"]
	var box = screens.begin("budget", UI.PAPER, 640)
	UI.label(box, "HESAP DEFTERİ", 28, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, ("Kesede %d kuruş var. Ödeyeceklerini işaretle." if not guest else "Kesede %d kuruş var. Defteri oda sahibi dolduruyor, sen yalnız bakarsın.") % state.money, 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	var summary := Label.new()
	var rows: Array = []
	var refresh := func() -> void:
		var total := 0
		for item: Dictionary in list:
			if chosen.has(item["id"]):
				total += item["cost"]
		for row: Array in rows:
			var item: Dictionary = row[1]
			(row[0] as Button).text = "%s   %s — %d kr" % ["[X]" if chosen.has(item["id"]) else "[   ]", item["label"], item["cost"]]
		summary.text = "Seçilen: %d kr      Kalacak: %d kr" % [total, state.money - total]
		summary.add_theme_color_override("font_color", UI.RED_INK if total > state.money else UI.INK)
		if net != null and net.active and net.hosting:
			net.to_all("ledger", chosen.duplicate())
	_refresh_page = refresh
	var toggle := func(id: String) -> void:
		if chosen.has(id):
			chosen.erase(id)
		else:
			var total := 0
			for item: Dictionary in list:
				if chosen.has(item["id"]) or item["id"] == id:
					total += item["cost"]
			if total <= state.money:
				chosen.append(id)
		refresh.call()
	for item: Dictionary in list:
		var b := UI.button(box, "", toggle.bind(item["id"]), Color(0.42, 0.3, 0.16))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if guest:
			b.disabled = true
			b.add_theme_color_override("font_disabled_color", Color(0.95, 0.92, 0.85))
			b.add_theme_stylebox_override("disabled", UI.style(Color(0.42, 0.3, 0.16), Color.TRANSPARENT, 8))
		rows.append([b, item])
	UI.rule(box)
	summary.add_theme_font_size_override("font_size", 20)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary)
	refresh.call()
	if guest:
		screens.buttons(box, [["Kapat", _capture]])
		return
	screens.buttons(box, [["Öde ve yat", func(): pay(list, chosen)], ["Biraz daha dur", _capture]])


func _capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	click_blocked = true


func pay(list: Array, paid: Array) -> void:
	done = true
	var result: Dictionary = state.sleep(list, paid, _rng)
	var lines: Array = result["lines"]
	var body := "\n".join(PackedStringArray(lines)) if not lines.is_empty() else "Sakin bir geceydi."
	if net != null and net.active:
		net.to_all("night", body + "\n\nKesede kalan: %d kr" % state.money)
	screens.message_page("night", "GECE", body + "\n\nKesede kalan: %d kr" % state.money,
			[["Devam", func(): finished.emit(result["over"])]])
