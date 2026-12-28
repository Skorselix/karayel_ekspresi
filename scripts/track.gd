extends Node3D
## Kapalı ray hattı: istasyonlar, ray blokları (A2001...), sapma hatları (B2001...), köprüler, ağaçlar.

const U = preload("res://scripts/util.gd")

const RADIUS := 2400.0       # hattın ortalama yarıçapı (büyütürsen hat uzar)
const RAIL_TOP := 0.35       # ray üstünün yerden yüksekliği
const PLATFORM_FRONT := 56.0  # peronun durak ortasından ileriye uzunluğu
const PLATFORM_BACK := 119.0  # ... geriye (VIP, bar, yük ve otel vagonu arkaya eklenir)
const SIDING := 168.0         # Haydarpaşa'da vinç hattının geriye uzunluğu
const CHUNK := 120.0         # ray bu uzunlukta parçalara bölünür; görünmeyen parça çizilmez
const RAIL_SIGHT := 260.0    # ray ve traverslerin çizildiği en uzak mesafe
const STATION_NAMES := ["Haydarpaşa", "İzmit", "Eskişehir"]
const LEG_BLOCKS := 7        # iki durak arasındaki blok sayısı
const SIDE_BLOCKS := [2, 4]  # her ayakta yanından sapma geçen bloklar (0'dan sayılır)
const BRIDGE_BLOCK := 4      # köprünün olduğu blok
const SIDE_SHIFT := 24.0     # sapma hattı ana hattan bu kadar uzakta gider
const SIDE_EASE := 230.0     # makastan sonra bu mesafede açılır
const BRIDGE_HALF := 11.0

var curve := Curve3D.new()
var length := 0.0
var stations: Array = []     # {name, offset}
var block_length := 0.0
var first_block := 0.0       # A2001'in başladığı yer
var side_blocks: Array = []  # sapma numarası -> yanından geçtiği blok
var side_on: Array = []      # makas sapmaya çevrili mi
var _line_of := {}           # blok -> sapma numarası
var _switch_lamps: Array = []
var levers: Array = []       # makas kolları: {node (tutulan yer), pivot}
var _bridges := {}           # blok -> [sağlam, yıkık]


func build() -> void:
	_make_curve()
	for i in STATION_NAMES.size():
		stations.append({"name": STATION_NAMES[i], "offset": fposmod(length * i / STATION_NAMES.size() + 60.0, length)})
	var count := LEG_BLOCKS * STATION_NAMES.size()
	block_length = length / count
	first_block = float(stations[0]["offset"]) + 62.0
	for i in count:
		if SIDE_BLOCKS.has(i % LEG_BLOCKS):
			_line_of[i] = side_blocks.size()
			side_blocks.append(i)
			side_on.append(false)
	_make_ground()
	_make_lines()
	for s in stations:
		_make_station(s)
	_make_signs()
	_make_poles()
	_make_trees()


# ---------------------------------------------------------------- konum

func main_pos(offset: float) -> Vector3:
	return curve.sample_baked(fposmod(offset, length), true)


## Sapma hattının ana hattan o noktadaki uzaklığı.
func shift_at(offset: float, line: int) -> float:
	var u := fposmod(offset - block_start(side_blocks[line]), length)
	if u >= block_length:
		return 0.0
	return SIDE_SHIFT * smoothstep(0.0, SIDE_EASE, u) * smoothstep(0.0, SIDE_EASE, block_length - u)


## line: -1 ana hat, yoksa o sapma hattı.
func line_pos(offset: float, line: int) -> Vector3:
	var p := main_pos(offset)
	if line < 0:
		return p
	var shift := shift_at(offset, line)
	if shift <= 0.0:
		return p
	var forward := (main_pos(offset + 1.0) - main_pos(offset - 1.0)).normalized()
	return p - forward.cross(Vector3.UP) * shift


func line_transform(offset: float, line: int) -> Transform3D:
	var forward := (line_pos(offset + 1.0, line) - line_pos(offset - 1.0, line)).normalized()
	return Transform3D(Basis.looking_at(forward, Vector3.UP), line_pos(offset, line))


## Trenin gittiği yol: makas çevriliyse sapmadan geçer.
func pos_at(offset: float) -> Vector3:
	var line: int = _line_of.get(block_of(offset), -1)
	return line_pos(offset, line if line >= 0 and side_on[line] else -1)


## offset noktasında -Z ekseni gidiş yönüne bakan dönüşüm.
func transform_at(offset: float) -> Transform3D:
	var p := pos_at(offset)
	var forward := (pos_at(offset + 1.0) - pos_at(offset - 1.0)).normalized()
	return Transform3D(Basis.looking_at(forward, Vector3.UP), p)


func block_start(block: int) -> float:
	return fposmod(first_block + block * block_length, length)


func block_of(offset: float) -> int:
	return int(fposmod(offset - first_block, length) / block_length)


func block_name(block: int) -> String:
	return "A%d" % (2001 + posmod(block, LEG_BLOCKS * STATION_NAMES.size()))


func side_name(line: int) -> String:
	return "B%d" % (2001 + line)


func side_of(block: int) -> int:
	return _line_of.get(block, -1)


func set_switch(line: int, on: bool) -> void:
	side_on[line] = on
	(levers[line]["pivot"] as Node3D).rotation.z = 0.62 if on else -0.62
	var lamps: Array = _switch_lamps[line]
	for i in 2:
		var lit: bool = (i == 1) == on
		var m: StandardMaterial3D = lamps[i]
		m.emission_energy_multiplier = 3.0 if lit else 0.0
		m.albedo_color = m.emission if lit else m.emission.darkened(0.85)


func break_bridge(block: int, broken: bool) -> void:
	if _bridges.has(block):
		_bridges[block][0].visible = not broken
		_bridges[block][1].visible = broken


# ---------------------------------------------------------------- kurulum

func _make_curve() -> void:
	var count := 48
	var points: Array[Vector3] = []
	for i in count:
		var a := TAU * i / count
		var r := RADIUS + 150.0 * sin(2.0 * a) + 70.0 * sin(3.0 * a + 1.0)
		points.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	curve.bake_interval = 1.0
	for i in count + 1:
		var p: Vector3 = points[i % count]
		var handle: Vector3 = (points[(i + 1) % count] - points[(i - 1 + count) % count]) / 6.0
		curve.add_point(p, -handle, handle)
	length = curve.get_baked_length()


## Kesit profillerini hat boyunca uzatarak tek parça mesh üretir.
func _extrude(profiles: Array, material: StandardMaterial3D, from: float, to: float, step: float,
		sight: float = 0.0, line: int = -1, parent: Node = self) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := int(ceil((to - from) / step))
	var prev := line_transform(from, line)
	for i in range(1, segments + 1):
		var next := line_transform(from + (to - from) * i / segments, line)
		for profile: Array in profiles:
			for j in profile.size() - 1:
				var a: Vector2 = profile[j]
				var b: Vector2 = profile[j + 1]
				var n2 := Vector2(-(b.y - a.y), b.x - a.x).normalized()
				var normal := prev.basis * Vector3(n2.x, n2.y, 0.0)
				var v0 := prev * Vector3(a.x, a.y, 0.0)
				var v1 := prev * Vector3(b.x, b.y, 0.0)
				var v2 := next * Vector3(b.x, b.y, 0.0)
				var v3 := next * Vector3(a.x, a.y, 0.0)
				for v in [v0, v2, v1, v0, v3, v2]:
					st.set_normal(normal)
					st.add_vertex(v)
		prev = next
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = sight
	parent.add_child(mi)


func _make_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(6400, 6400)
	var grass := U.mesh(self, plane, Vector3(0, -0.03, 0), U.mat(Color(0.2, 0.28, 0.16), 1.0))
	grass.layers = 2       # vagon lambaları zemini etkilemesin
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Balast, raylar ve traversler.
func _build_line(from: float, to: float, line: int, parent: Node = self) -> void:
	var gravel: StandardMaterial3D = U.mat(Color(0.45, 0.42, 0.38), 0.99)
	var steel: StandardMaterial3D = U.mat(Color(0.42, 0.42, 0.45), 0.36, 0.8)
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(2.4, 0.1, 0.24)
	var rails: Array = []
	for x: float in [-0.75, 0.75]:
		rails.append([Vector2(x - 0.05, 0.2), Vector2(x - 0.05, RAIL_TOP), Vector2(x + 0.05, RAIL_TOP), Vector2(x + 0.05, 0.2)])
	var chunks := maxi(1, int(ceil((to - from) / CHUNK)))
	for i in chunks:
		var a := from + (to - from) * i / chunks
		var b := from + (to - from) * (i + 1) / chunks
		_extrude([[Vector2(-2.3, 0.0), Vector2(-1.6, 0.1), Vector2(1.6, 0.1), Vector2(2.3, 0.0)]],
				gravel, a, b, 10.0, RAIL_SIGHT * 1.5, line, parent)
		_extrude(rails, steel, a, b, 6.0, RAIL_SIGHT, line, parent)
		var list: Array = []
		var count := int((b - a) / 0.9)
		for k in count:
			var t := line_transform(a + (b - a) * (k + 0.5) / count, line)
			t.origin.y = 0.15
			list.append(t)
		_multimesh(sleeper, U.mat(Color(0.28, 0.18, 0.1), 1.0), list, 200.0, false, parent)


func _make_lines() -> void:
	for block in LEG_BLOCKS * STATION_NAMES.size():
		var from := first_block + block * block_length
		var to := from + block_length
		if block % LEG_BLOCKS == BRIDGE_BLOCK:
			var mid := (from + to) / 2.0
			_build_line(from, mid - BRIDGE_HALF, -1)
			_build_line(mid + BRIDGE_HALF, to, -1)
			_make_bridge(block, mid)
		else:
			_build_line(from, to, -1)
	for line in side_blocks.size():
		var from: float = first_block + side_blocks[line] * block_length
		_build_line(from, from + block_length, line)


## Dere üstündeki köprü (ana hatta ve sapmada). Ana hattaki depremde yıkılabilir.
func _make_bridge(block: int, mid: float) -> void:
	var iron := U.mat(Color(0.26, 0.16, 0.13), 0.7, 0.4)
	var stone := U.mat(Color(0.4, 0.39, 0.37), 1.0)
	var water := U.mat(Color(0.05, 0.08, 0.12), 0.1, 0.4)
	var river := U.node(self)
	river.transform = line_transform(mid, -1)
	U.box(river, Vector3(170, 0.02, 14), Vector3(-10, -0.01, 0), water)
	U.bake(river, [], false)
	var whole := U.node(self)
	_build_line(mid - BRIDGE_HALF, mid + BRIDGE_HALF, -1, whole)
	for line: int in [-1, side_of(block)]:
		var span := U.node(whole if line < 0 else self)
		span.transform = line_transform(mid, line)
		for x: float in [-2.45, 2.45]:
			U.box(span, Vector3(0.18, 0.3, 22), Vector3(x, 0.3, 0), iron)
			U.box(span, Vector3(0.18, 0.22, 17), Vector3(x, 3.4, 0), iron)
			for i in 6:
				U.box(span, Vector3(0.14, 3.3, 0.16), Vector3(x, 1.8, -8.5 + i * 3.4), iron)
				if i < 5:
					U.box(span, Vector3(0.1, 4.6, 0.12), Vector3(x, 1.8, -6.8 + i * 3.4), iron, Vector3(0.82 if i % 2 else -0.82, 0, 0))
			for z: float in [-11.0, 11.0]:
				U.box(span, Vector3(0.9, 0.9, 1.4), Vector3(x, 0.2, z), stone)
		U.bake(span, [], false)
	var ruin := U.node(self)
	ruin.transform = line_transform(mid, -1)
	U.box(ruin, Vector3(5.2, 0.03, 20), Vector3(0, 0.02, 0), U.mat(Color(0.01, 0.012, 0.02), 0.2))
	for i in 7:
		var side := -1.0 if i % 2 else 1.0
		U.box(ruin, Vector3(0.18, 0.25, 6.5), Vector3(side * (0.6 + i * 0.3), 0.5, -7.0 + i * 2.4), iron,
				Vector3(0.35 * side, 0.4 * side + i * 0.2, 0.3))
	for x: float in [-0.75, 0.75]:
		U.box(ruin, Vector3(0.1, 0.12, 5.0), Vector3(x, -0.1, 9.0), U.mat(Color(0.42, 0.42, 0.45), 0.35, 0.8), Vector3(-0.25, 0.1 * x, 0))
	U.bake(ruin, [], false)
	ruin.visible = false
	_bridges[block] = [whole, ruin]


## Hattın solunda, elle çevrilen makas kolu.
func _make_lever(post: Node3D, title: String) -> Dictionary:
	var iron := U.mat(Color(0.14, 0.14, 0.15), 0.5, 0.5)
	var at := Vector3(-2.9, 0.0, 0.0)
	U.box(post, Vector3(0.9, 0.12, 0.6), at + Vector3(0, 0.06, 0), U.mat(Color(0.4, 0.38, 0.35), 1.0))
	U.box(post, Vector3(0.4, 0.3, 0.34), at + Vector3(0, 0.25, 0), iron)
	U.box(post, Vector3(2.2, 0.05, 0.06), at + Vector3(1.2, 0.16, 0), iron)      # raya giden çubuk
	var pivot := U.node(post, at + Vector3(0, 0.34, 0))
	U.box(pivot, Vector3(0.05, 1.05, 0.05), Vector3(0, 0.52, 0), U.mat(Color(0.75, 0.75, 0.78), 0.35, 0.8))
	U.sphere(pivot, 0.13, Vector3(0, 0.32, 0), U.mat(Color(0.7, 0.08, 0.05), 0.5))
	U.cyl(pivot, 0.04, 0.2, Vector3(0, 1.05, 0), U.mat(Color(0.9, 0.85, 0.7), 0.5))
	U.cyl(post, 0.04, 1.9, at + Vector3(-0.5, 0.95, 0), iron, Vector3.ZERO, -1.0, 8)
	U.sphere(post, 0.1, at + Vector3(-0.5, 1.95, 0), U.glow(Color(1.0, 0.75, 0.35), 3.0))
	var sign := U.label(post, "MAKAS  " + title, at + Vector3(-0.5, 2.25, 0), 0.0055)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end = 60.0
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3(-0.2, 2.0, 0)
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.6
	lamp.omni_range = 5.5
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	post.add_child(lamp)
	return {"node": U.node(post, at + Vector3(0, 0.95, 0)), "pivot": pivot}


## Blok tabelaları ve makas lambaları.
func _make_signs() -> void:
	var dark := U.mat(Color(0.12, 0.12, 0.13))
	for block in LEG_BLOCKS * STATION_NAMES.size():
		var post := U.node(self)
		post.transform = line_transform(block_start(block) + 6.0, -1)
		U.cyl(post, 0.05, 2.6, Vector3(3.1, 1.3, 0), dark, Vector3.ZERO, -1.0, 8)
		U.box(post, Vector3(1.3, 0.5, 0.06), Vector3(3.1, 2.7, 0), U.mat(Color(0.85, 0.83, 0.75)))
		var name_label := U.label(post, block_name(block), Vector3(3.1, 2.7, 0.045), 0.011, Vector3.ZERO, Color(0.1, 0.08, 0.06))
		name_label.outline_size = 0
		U.bake(post, [], false)
	for line in side_blocks.size():
		var post := U.node(self)
		post.transform = line_transform(block_start(side_blocks[line]) - 14.0, -1)
		U.cyl(post, 0.07, 4.2, Vector3(3.1, 2.1, 0), dark, Vector3.ZERO, -1.0, 8)
		U.box(post, Vector3(0.9, 0.5, 0.3), Vector3(3.1, 4.2, 0), dark)
		var lamps: Array = []
		for i in 2:      # yeşil: ana hat, sarı: sapma
			var m := U.glow(Color(0.1, 1.0, 0.3) if i == 0 else Color(1.0, 0.7, 0.05), 3.0)
			m.disable_fog = true
			U.sphere(post, 0.17, Vector3(3.3 - i * 0.4, 4.2, 0.16), m)
			lamps.append(m)
		_switch_lamps.append(lamps)
		U.label(post, "%s | %s" % [side_name(line), block_name(side_blocks[line])], Vector3(3.1, 3.7, 0.05), 0.009)
		levers.append(_make_lever(post, side_name(line)))
		U.bake(post, [], false)
		set_switch(line, false)
		var sign_post := U.node(self)
		sign_post.transform = line_transform(block_start(side_blocks[line]) + SIDE_EASE, line)
		U.cyl(sign_post, 0.05, 2.6, Vector3(3.1, 1.3, 0), dark, Vector3.ZERO, -1.0, 8)
		U.box(sign_post, Vector3(1.3, 0.5, 0.06), Vector3(3.1, 2.7, 0), U.mat(Color(0.95, 0.75, 0.2)))
		var side_label := U.label(sign_post, side_name(line), Vector3(3.1, 2.7, 0.045), 0.011, Vector3.ZERO, Color(0.1, 0.08, 0.06))
		side_label.outline_size = 0
		U.bake(sign_post, [], false)


func _multimesh(m: Mesh, material: Material, transforms: Array, sight: float = 0.0, shadow: bool = true,
		parent: Node = self) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.visibility_range_end = sight
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


func _make_station(station: Dictionary) -> void:
	var center: float = station["offset"]
	var main := center == float(stations[0]["offset"])      # Haydarpaşa: binası workshop.gd'de
	var concrete := U.mat(Color(0.66, 0.64, 0.6))
	# Peron (trenin sağında)
	_extrude([[Vector2(1.95, 0.0), Vector2(1.95, 1.3), Vector2(5.8, 1.3), Vector2(5.8, 0.0)]],
			concrete.duplicate(), center - PLATFORM_BACK, center + PLATFORM_FRONT, 4.0)
	_extrude([[Vector2(2.0, 1.31), Vector2(2.25, 1.31)]],
			U.mat(Color(0.95, 0.8, 0.15)).duplicate(), center - PLATFORM_BACK, center + PLATFORM_FRONT, 4.0)

	var t := transform_at(center)
	var root := Node3D.new()
	root.transform = t
	add_child(root)
	# İstasyon binası
	var wall := U.mat(Color(0.9, 0.78, 0.55))
	var roof := U.mat(Color(0.62, 0.2, 0.14))
	if not main:
		U.box(root, Vector3(5.0, 4.2, 14.0), Vector3(9.0, 2.1, 0), wall)
		U.box(root, Vector3(3.6, 0.3, 15.0), Vector3(7.6, 4.85, 0), roof, Vector3(0, 0, 0.45))
		U.box(root, Vector3(3.6, 0.3, 15.0), Vector3(10.4, 4.85, 0), roof, Vector3(0, 0, -0.45))
		for z: float in [-4.5, -1.5, 1.5, 4.5]:
			U.box(root, Vector3(0.1, 1.4, 1.1), Vector3(6.47, 2.9, z), U.mat(Color(0.2, 0.3, 0.45), 0.2, 0.3))
		U.box(root, Vector3(0.1, 2.0, 1.4), Vector3(6.47, 2.3, 0), U.mat(Color(0.3, 0.17, 0.08)))
		U.box(root, Vector3(0.12, 0.75, 4.6), Vector3(6.45, 4.0, 0), U.mat(Color(0.08, 0.2, 0.45)))
		U.label(root, station["name"], Vector3(6.37, 4.0, 0), 0.016, Vector3(0, -PI / 2, 0))
	# Peronun iki ucundaki tabelalar (yaklaşırken görünür)
	for z: float in [-PLATFORM_FRONT + 3.0, PLATFORM_BACK - 3.0]:
		var sign_t := transform_at(center - z)
		var sign_root := Node3D.new()
		sign_root.transform = sign_t
		add_child(sign_root)
		U.cyl(sign_root, 0.06, 2.2, Vector3(4.6, 2.4, 0), U.mat(Color(0.2, 0.2, 0.2)))
		U.box(sign_root, Vector3(2.6, 0.7, 0.08), Vector3(4.6, 3.7, 0), U.mat(Color(0.08, 0.2, 0.45)))
		U.label(sign_root, station["name"], Vector3(4.6, 3.7, 0.06), 0.011)
		U.label(sign_root, station["name"], Vector3(4.6, 3.7, -0.06), 0.011, Vector3(0, PI, 0))
	# Lambalar ve banklar
	for i in 6:
		var off := center - PLATFORM_BACK + 8.0 + i * (PLATFORM_FRONT + PLATFORM_BACK - 16.0) / 5.0
		var p := Node3D.new()
		p.transform = transform_at(off)
		add_child(p)
		U.cyl(p, 0.05, 2.6, Vector3(5.5, 2.6, 0), U.mat(Color(0.15, 0.15, 0.16)))
		U.sphere(p, 0.18, Vector3(5.5, 4.0, 0), U.glow(Color(1.0, 0.9, 0.6), 0.8))
		if i in [0, 4]:      # ortadaki ikmal deposunun önünü kapatmasın
			U.box(p, Vector3(0.5, 0.08, 2.0), Vector3(5.0, 1.75, 2.0), U.mat(Color(0.4, 0.25, 0.12)))
			U.box(p, Vector3(0.4, 0.4, 0.1), Vector3(5.05, 1.5, 1.2), U.mat(Color(0.2, 0.2, 0.2)))
			U.box(p, Vector3(0.4, 0.4, 0.1), Vector3(5.05, 1.5, 2.8), U.mat(Color(0.2, 0.2, 0.2)))
		if i % 2 == 1 or i == 0:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(5.3, 3.9, 0)
			lamp.light_color = Color(1.0, 0.82, 0.55)
			lamp.light_energy = 5.0
			lamp.omni_range = 17.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 150.0
			p.add_child(lamp)
		U.bake(p)
	U.bake(root)


func _near_station(offset: float) -> bool:
	for i in stations.size():
		var d := wrapf(offset - float(stations[i]["offset"]), -length / 2.0, length / 2.0)
		if d > -(PLATFORM_BACK if i > 0 else SIDING) - 10.0 and d < PLATFORM_FRONT + 10.0:
			return true
	return false


func _make_poles() -> void:
	var wood := U.mat(Color(0.3, 0.2, 0.12))
	var off := 0.0
	while off < length:
		var line := side_of(block_of(off))
		var shift := shift_at(off, line) if line >= 0 else 0.0
		if not _near_station(off) and (shift < 0.8 or shift > 9.0):
			var p := Node3D.new()
			p.transform = transform_at(off)
			add_child(p)
			U.cyl(p, 0.1, 6.0, Vector3(-4.5, 3.0, 0), wood, Vector3.ZERO, 0.07, 8)
			U.box(p, Vector3(1.2, 0.1, 0.1), Vector3(-4.5, 5.7, 0), wood)
			U.bake(p, [], false)
		off += 60.0


func _make_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1923
	var trunks := {}      # dilim -> ağaçlar (her dilim ayrı çizilir, arkada kalanlar çizilmez)
	var crowns := {}
	var planted := 0
	var tries := 0
	while planted < 6000 and tries < 12000:
		tries += 1
		var off := rng.randf() * length
		var x := rng.randf_range(11.0, 150.0) * (-1.0 if rng.randf() < 0.5 else 1.0)
		if x < 0.0 and x > -SIDE_SHIFT - 12.0 and side_of(block_of(off)) >= 0:
			continue
		if absf(x) < 45.0 and _near_station(off):
			continue
		if x < -8.0 and x > -66.0 and block_of(off) % LEG_BLOCKS == 1 and absf(fposmod(off - first_block, block_length) - block_length / 2.0) < 36.0:
			continue      # köy, değirmen ve karakolun yeri (outpost.gd)
		if block_of(off) % LEG_BLOCKS == BRIDGE_BLOCK \
				and absf(fposmod(off - first_block, block_length) - block_length / 2.0) < 11.0:
			continue
		var p := line_transform(off, -1) * Vector3(x, 0, 0)
		var k := rng.randf_range(0.7, 1.7)
		var basis := Basis().scaled(Vector3(k, k, k))
		var slice := int(off / length * 110.0) * 2 + (1 if x > 0.0 else 0)
		if not trunks.has(slice):
			trunks[slice] = []
			crowns[slice] = []
		planted += 1
		trunks[slice].append(Transform3D(basis, p + Vector3(0, 0.9 * k, 0)))
		crowns[slice].append(Transform3D(basis, p + Vector3(0, 3.6 * k, 0)))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.25
	trunk.height = 1.8
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.6
	crown.height = 4.0
	crown.radial_segments = 8
	crown.rings = 1
	trunk.cap_top = false
	trunk.cap_bottom = false
	crown.cap_top = false
	for slice in trunks:
		_multimesh(trunk, U.mat(Color(0.32, 0.2, 0.1)), trunks[slice], 240.0, false)
		_multimesh(crown, U.mat(Color(0.13, 0.36, 0.18), 1.0), crowns[slice], 260.0, false)
