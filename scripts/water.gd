extends Node3D
## Trenin su işi: temiz su ve atık deposu (lokomotifin sol altında), duraklarda yerdeki hortumlar.
## Hortumun durumu: "yer" (durakta serili), "el" (birinin elinde), "bagli" (kapağa takılı, akıyor).

const U = preload("res://scripts/util.gd")
const Sfx = preload("res://scripts/sfx.gd")

# --- Zorluk ayarları (depolar 0–100) ---
const FILL := 11.0               # hortum takılıyken saniyede dolan temiz su
const EMPTY := 13.0              # ... boşalan atık
const LOW := 15.0                # temiz su bunun altındayken lamba yanar
const HIGH := 85.0               # atık bunun üstündeyken
const DRY := 2.0                 # bunun altında musluklar akmaz
const USES := {"wc": [4.0, 5.0], "cay": [2.0, 0.5], "kahve": [1.5, 0.5], "camasir": [6.0, 6.0], "paspas": [1.5, 1.5], "dus": [5.0, 5.0]}      # [temiz su, atık]
const LENGTH := 30.0             # hortumun yetiştiği en uzak yer (m)
const STAND := Vector2(-3.25, -24.0)      # hortumların durak ortasına göre yeri (x, z; eksi: ileri)
const KINDS := ["atik", "su"]
const NAME := {"atik": "Atık hortumu", "su": "Temiz su hortumu"}
const COLOR := {"atik": Color(0.33, 0.2, 0.1), "su": Color(0.12, 0.38, 0.62)}

var day
var train
var clean := 100.0
var waste := 0.0
var hoses := {"atik": {"state": "yer", "by": 0}, "su": {"state": "yer", "by": 0}}
var _pipes := {}                  # hortumun çizimi
var _drawn := {}
var _rests := []                  # durakta yerde duran hortum uçları [{atik, su}]
var _flow: AudioStreamPlayer
var _told := {}


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_flow = Sfx.player(self, Sfx.noise_burst(0.8, 1.2, 0.7, 0.25), -14.0)
	var track = day.track
	for i in track.stations.size():
		var root := U.node(self)
		root.transform = track.transform_at(track.stations[i]["offset"])
		var rest := {}
		for k in 2:
			var id: String = KINDS[k]
			var at := Vector3(STAND.x, 0.0, STAND.y + 1.6 * k)
			_stand(root, id, at)
			var coil := U.node(root, at)
			_coil(coil, id)
			rest[id] = coil
			var spot := U.node(root, at + Vector3(0.35, 0.15, 0.25))
			train.interactables.append({"node": spot, "radius": 0.6, "kind": "hose", "which": id, "station": i, "ground": true})
		_rests.append(rest)
		U.bake(root)
	for id: String in KINDS:
		var m := MeshInstance3D.new()
		m.material_override = U.mat(COLOR[id], 0.55)
		m.top_level = true
		add_child(m)
		_pipes[id] = m


## Yerdeki su kulesi ayağı ya da kanalizasyon kapağı.
func _stand(n: Node3D, id: String, at: Vector3) -> void:
	var iron := U.mat(Color(0.2, 0.21, 0.23), 0.5, 0.5)
	var paint := U.mat(COLOR[id], 0.5)
	U.cyl(n, 0.24, 0.06, at + Vector3(-0.2, 0.03, 0), iron)
	if id == "su":
		U.cyl(n, 0.09, 0.75, at + Vector3(-0.2, 0.4, 0), paint)
		U.sphere(n, 0.12, at + Vector3(-0.2, 0.8, 0), paint)
		U.cyl(n, 0.05, 0.2, at + Vector3(-0.08, 0.6, 0), iron, Vector3(0, 0, PI / 2))
	else:
		U.cyl(n, 0.3, 0.12, at + Vector3(-0.2, 0.06, 0), iron)
		U.cyl(n, 0.12, 0.2, at + Vector3(-0.2, 0.18, 0), paint)
	var text := U.label(n, "TEMİZ SU" if id == "su" else "ATIK", at + Vector3(-0.2, 1.15 if id == "su" else 0.75, 0), 0.005, Vector3.ZERO, COLOR[id].lightened(0.55))
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.visibility_range_end = 40.0


func _coil(n: Node3D, id: String) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.22
	ring.outer_radius = 0.3
	ring.rings = 22
	ring.ring_segments = 7
	for k in 3:
		U.mesh(n, ring, Vector3(0.35, 0.05 + k * 0.07, 0.25), U.mat(COLOR[id], 0.55)).scale = Vector3.ONE * (1.0 - 0.06 * k)
	U.cyl(n, 0.055, 0.16, Vector3(0.62, 0.22, 0.25), U.mat(Color(0.85, 0.65, 0.22), 0.35, 0.85), Vector3(0, 0, PI / 2))


# ---------------------------------------------------------------- kullanım

## Temiz su var mı ve atık deposunda yer kaldı mı? "" ya da sebebi.
func why_dry(what: String) -> String:
	if clean < maxf(DRY, USES[what][0]):
		return "Temiz su deposu boş"
	if waste >= 100.0:
		return "Atık deposu dolu"
	return ""


func use(what: String) -> void:
	clean = maxf(clean - USES[what][0], 0.0)
	waste = minf(waste + USES[what][1], 100.0)
	if waste >= 100.0 and not _told.has("atik"):
		_told["atik"] = true
		day.announce("ATIK DEPOSU DOLDU! Tuvaletler kapandı. Durakta soldan in, hortumla boşalt.", 6.0)
	if clean <= DRY + 2.0 and not _told.has("su"):
		_told["su"] = true
		day.announce("TEMİZ SU BİTTİ! Çay, kahve, tuvalet yok. Durakta soldan in, depoyu doldur.", 6.0)


## Kalkışa engel: hortum hâlâ takılı.
func busy() -> String:
	for id: String in KINDS:
		if hoses[id]["state"] == "bagli":
			return "%s hâlâ takılı! Soldan in, çıkar." % NAME[id]
	return ""


func hint() -> String:
	if waste < 50.0 and clean > 50.0:
		return ""
	return "\nAtık %%%d, su %%%d: soldan in, hortumları tak" % [roundi(waste), roundi(clean)]


# ---------------------------------------------------------------- hortumlar

func carried(player) -> String:
	for id: String in KINDS:
		if hoses[id]["state"] == "el" and hoses[id]["by"] == player.id:
			return id
	return ""


func prompt_hose(it: Dictionary, player) -> String:
	var id: String = it["which"]
	if carried(player) == id:
		return "[E] Hortumu yere bırak"
	return "[E] %s: al, lokomotifin sol altındaki kapağa tak" % NAME[id] if hoses[id]["state"] == "yer" else ""


func take(it: Dictionary, player) -> void:
	var id: String = it["which"]
	if carried(player) == id:
		_drop(id)
	elif hoses[id]["state"] == "yer":
		if carried(player) != "":
			_drop(carried(player))
		hoses[id] = {"state": "el", "by": player.id}
		player.message.emit("%s elinde. Lokomotifin sol altında %s kapağına tak." % [NAME[id], "ATIK" if id == "atik" else "SU"])


func _drop(id: String) -> void:
	hoses[id] = {"state": "yer", "by": 0}


func drop_by(player) -> bool:
	var id := carried(player)
	if id == "":
		return false
	_drop(id)
	return true


func level(id: String) -> float:
	return waste if id == "atik" else clean


func prompt_cap(it: Dictionary, player) -> String:
	var id: String = it["which"]
	var words := "%s DEPOSU  %%%d" % ["ATIK" if id == "atik" else "TEMİZ SU", roundi(level(id))]
	if hoses[id]["state"] == "bagli":
		return words + "\n[E] Hortumu çıkar"
	var mine := carried(player)
	if mine == id:
		return words + "\n[E] Hortumu tak"
	if mine != "":
		return words + "\nBu hortum buraya olmaz"
	return words + ("\nHortumu yerden al, buraya tak" if day.phase != "driving" else "\nDurakta hortumla %s" % ("boşaltılır" if id == "atik" else "doldurulur"))


func use_cap(it: Dictionary, player) -> void:
	var id: String = it["which"]
	if hoses[id]["state"] == "bagli":
		_drop(id)
		train._snd_clack.play()
		player.message.emit("Hortum çıkarıldı, yerine serildi.")
	elif carried(player) == id:
		hoses[id] = {"state": "bagli", "by": 0}
		train._snd_clack.play()
		player.message.emit("Hortum takıldı: %s." % ("atık boşalıyor" if id == "atik" else "temiz su doluyor"))
	elif carried(player) != "":
		player.message.emit("Yanlış kapak. Kahverengi hortum ATIK'a, mavi hortum SU'ya.")


## Hortumların o an bağlı olduğu durak.
func _here() -> int:
	return day.here()


func _outlet(id: String) -> Vector3:
	var k := KINDS.find(id)
	return day.track.transform_at(day.track.stations[_here()]["offset"]) * Vector3(STAND.x - 0.1, 0.2, STAND.y + 1.6 * k)


func update(delta: float) -> void:
	for id: String in KINDS:
		var h: Dictionary = hoses[id]
		if h["state"] == "el":
			var p = null
			for q in day.players:
				if q.id == h["by"]:
					p = q
			if p == null or not p.on_ground or p.down or day.phase == "driving" or _hand(p).distance_to(_outlet(id)) > LENGTH:
				_drop(id)
				if p != null and not p.down:
					p.message.emit("Hortum elinden bırakıldı." if p.on_ground else "Hortumu yerde bıraktın.")
		elif h["state"] == "bagli":
			var before := level(id)
			if id == "atik":
				waste = maxf(waste - EMPTY * delta, 0.0)
				if before > 0.0 and waste <= 0.0:
					day.orders._ding.play()
					day.announce("Atık deposu boşaldı. Hortumu çıkar.", 4.0)
			else:
				clean = minf(clean + FILL * delta, 100.0)
				if before < 100.0 and clean >= 100.0:
					day.orders._ding.play()
					day.announce("Temiz su deposu doldu. Hortumu çıkar.", 4.0)
	if waste < HIGH:
		_told.erase("atik")
	if clean > LOW:
		_told.erase("su")
	show_all()


func _hand(p) -> Vector3:
	return train.walker_transform(p.pos.x, p.pos.y, p.floor_y() + 0.95) * (Basis(Vector3.UP, p.yaw) * Vector3(0.28, 0, -0.45))


## Herkesin ekranında: hortumlar, sular, depoların göstergesi.
func show_all() -> void:
	var here := _here()
	var flowing := false
	for id: String in KINDS:
		var h: Dictionary = hoses[id]
		for i in _rests.size():
			_rests[i][id].visible = h["state"] == "yer" or i != here
		var end: Variant = null
		if h["state"] == "bagli":
			end = (train.tank_caps[id] as Node3D).global_transform * Vector3(-0.12, 0, 0)
			flowing = flowing or (waste > 0.0 if id == "atik" else clean < 100.0)
		elif h["state"] == "el":
			end = _hand_of(h["by"])
		_pipes[id].visible = end != null
		if end != null:
			var from := _outlet(id)
			var key := [from.snappedf(0.02), (end as Vector3).snappedf(0.02)]
			if _drawn.get(id, []) != key:
				_drawn[id] = key
				_pipes[id].mesh = tube(_curve(from, end, KINDS.find(id)), 0.045)
				_pipes[id].global_transform = Transform3D.IDENTITY
		(train.tank_labels[id] as Label3D).text = "%s\n%%%d" % ["ATIK" if id == "atik" else "SU", roundi(level(id))]
	if flowing and not _flow.playing:
		_flow.play()


func _hand_of(id: int) -> Variant:
	for p in day.players:
		if p.id == id or (day.guest and day.net != null and id == day.multiplayer.get_unique_id() and p == day.player):
			return _hand(p)
	if day.mates.has(id):
		var m = day.mates[id]
		return m.global_transform * Vector3(0.25, 0.95, -0.35)
	return null


## Yere serilen, ucu kalkan hortumun yolu.
func _curve(from: Vector3, to: Vector3, k: int) -> PackedVector3Array:
	var list := PackedVector3Array()
	var ground := minf(from.y, 0.08)
	var side := (to - from).cross(Vector3.UP).normalized()
	for i in 25:
		var t := i / 24.0
		var p := from.lerp(to, t)
		var low := ground + 0.06
		p.y = lerpf(from.y, low, smoothstep(0.0, 0.12, t)) if t < 0.6 else lerpf(low, to.y, smoothstep(0.72, 1.0, t))
		p += side * sin(t * PI * 3.0 + k) * 0.28 * sin(t * PI)
		list.append(p)
	return list


## Noktalar boyunca boru.
static func tube(points: PackedVector3Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 7
	for i in points.size():
		var ahead := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var x := ahead.cross(Vector3.UP).normalized() if absf(ahead.y) < 0.98 else Vector3.RIGHT
		var y := x.cross(ahead)
		for k in SIDES:
			var a := TAU * k / SIDES
			var n := x * cos(a) + y * sin(a)
			st.set_normal(n)
			st.add_vertex(points[i] + n * r)
	for i in points.size() - 1:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			for v: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				st.add_index(v)
	return st.commit()


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return [snappedf(clean, 1.0), snappedf(waste, 1.0), hoses.duplicate(true)]


func net_apply(s: Array) -> void:
	clean = s[0]
	waste = s[1]
	hoses = s[2]
