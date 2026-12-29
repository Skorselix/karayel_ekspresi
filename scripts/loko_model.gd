extends RefCounted
## Blender'da yapılan lokomotif (modeller/lokomotif.glb): gövde, tekerlekler, kollar, yükseltme parçaları.
## Model oyunun eksenlerindedir. Sağ yan modellenmiştir, sol yan onun aynasıdır.

const FILE := "res://modeller/lokomotif.glb"
const SKIN := "res://modeller/"

const AXLES := [-2.35, -1.05, 0.25, 1.55, 2.85]
const WHEEL := 0.58          # büyük teker yarıçapı
const CRANK := 0.25          # biyel muylusunun teker merkezine uzaklığı
const RODS_X := 0.749        # kolların yandaki başlangıcı
const MAIN := 3.42           # biyel boyu
const ECCENTRIC := 1.52      # eksantrik kolu
const RADIUS := 1.98         # ayar kolu
const LEVER := 0.62          # birleştirme kolu
const LINK_AT := Vector2(0.84, -1.25)      # salınan kulisin mili (y, z)
const LINK_ARM := 0.35

static var _meshes := {}
static var _skins := {}


static func part(name: String) -> Mesh:
	if _meshes.is_empty():
		var root: Node = (load(FILE) as PackedScene).instantiate()
		for node in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name)] = node.mesh
		root.free()
	return _meshes[name]


## Boya, pas ve metal pişmiş kaplamalardan gelir; üstüne döşenen ince kabartma ve
## gece göğünün ıslak boyadaki yansıması eklenir (oyunda gerçek bir gökyüzü yok).
const SHINE := """
shader_type spatial;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform sampler2D fine : filter_linear_mipmap, repeat_enable;
uniform sampler2D bump : filter_linear_mipmap, repeat_enable;
uniform float bumps = 0.16;
uniform float mirror = 2.0;
const vec3 NIGHT = vec3(0.24, 0.31, 0.45);
void fragment() {
	vec3 o = texture(orm, UV).rgb;
	vec3 c = texture(paint, UV).rgb * mix(1.0, texture(fine, UV2 * 1.6).r, 0.8);
	vec2 b = texture(bump, UV2 * 1.6).rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (TANGENT * b.x + BINORMAL * b.y) * bumps);
	float rough = clamp(o.g * 0.88, 0.14, 1.0);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = o.b;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = 0.5;
	vec3 up = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(-0.12, 0.10 + rough * 0.4, up.y) * mix(1.0, 0.42, smoothstep(0.1, 0.9, up.y));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 shine = mix(vec3(0.05), c, o.b);
	shine += (max(vec3(1.0 - rough), shine) - shine) * edge;
	EMISSION = (NIGHT * sky * shine * (1.15 - rough) + c * (1.0 - o.b) * NIGHT * 0.11 * (0.6 + 0.4 * up.y)) * o.r * mirror;
}
"""


## which: "lokomotif" (gövde) ya da "tekerlek" (hareketli parçalar, kömür vagonu, yükseltmeler).
static func skin(which: String) -> ShaderMaterial:
	if not _skins.has(which):
		if not _skins.has("shader"):
			var shader := Shader.new()
			shader.code = SHINE
			_skins["shader"] = shader
		var m := ShaderMaterial.new()
		m.shader = _skins["shader"]
		m.set_shader_parameter("paint", load(SKIN + which + "_boya.jpg"))
		m.set_shader_parameter("orm", load(SKIN + which + "_yuzey.jpg"))
		m.set_shader_parameter("fine", load(SKIN + "ince_boya.png"))
		m.set_shader_parameter("bump", load(SKIN + "ince_kabartma.png"))
		_skins[which] = m
	return _skins[which]


## side: +1 sağ, -1 sol (aynası). turn: x ekseninde başlangıç açısı.
static func put(parent: Node, name: String, which: String, at := Vector3.ZERO, side := 1.0, turn := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = part(name)
	mi.material_override = skin(which)
	mi.transform = Transform3D(Basis(Vector3.RIGHT, turn) * Basis.from_scale(Vector3(side, 1, 1)), at)
	parent.add_child(mi)
	return mi


static func _wheel(train, car: Node3D, name: String, at: Vector3, r: float) -> Node3D:
	var hub := Node3D.new()
	hub.position = at
	car.add_child(hub)
	var side := signf(at.x)
	put(hub, name, "tekerlek", Vector3.ZERO, side, PI / 2.0 if side > 0.0 else 0.0)
	train.wheels.append({"node": hub, "radius": r})
	return hub


static func build(train, car: Node3D) -> void:
	for piece: String in ["On", "Orta", "Arka"]:      # ayrı ayrı: her parça yalnız yakınındaki ışıkları hesaplar
		put(car, "Govde" + piece, "lokomotif")
		_rivets(put(car, "Percin" + piece, "lokomotif"))
	for side: float in [-1.0, 1.0]:
		for z: float in AXLES:
			var hub := _wheel(train, car, "Teker", Vector3(RODS_X * side, WHEEL, z), WHEEL)
			put(train.add_kit(_holder(hub), "dingil"), "Kit_dingil", "tekerlek", Vector3.ZERO, side)
		var rod := {"side": side}
		for entry: Array in [["coupling", "Kuplaj"], ["main", "Biyel"], ["cross", "Kroshed"], ["eccentric", "Eksantrik"], ["arm", "DonerKol"],
				["link", "Kulis"], ["radius", "Yaricap"], ["lever", "ValfKolu"], ["valve", "ValfMili"]]:
			rod[entry[0]] = put(car, entry[1], "tekerlek", Vector3.ZERO, side)
		train.rods.append(rod)
		move(rod, 0.0)
	for id: String in ["kazan", "ikiz", "fren", "kompund"]:
		put(train.add_kit(_holder(car), id), "Kit_" + id, "tekerlek")


static func _holder(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	return n


## Perçinler gölge düşürmez, uzaktan çizilmez.
static func _rivets(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0


static func build_tender(train, car: Node3D) -> void:
	put(car, "Tender", "tekerlek")
	_rivets(put(car, "TenderPercin", "tekerlek"))
	for z: float in [-2.2, -1.0, 1.0, 2.2]:
		for x: float in [-0.75, 0.75]:
			_wheel(train, car, "Kucuk", Vector3(x, 0.42, z), 0.42)


## Bir yandaki bütün kolları tekerin açısına göre yerleştirir (Walschaerts düzeni).
static func move(rod: Dictionary, angle: float) -> void:
	var side: float = rod["side"]
	var a := angle + (PI / 2.0 if side > 0.0 else 0.0)
	var x := RODS_X * side
	var axle := Vector2(WHEEL, AXLES[2])
	var pin := axle + Vector2(cos(a), sin(a)) * CRANK                 # biyel muylusu (y, z)
	_place(rod["coupling"], x, pin, 0.0)
	var head := Vector2(WHEEL, pin.y - sqrt(MAIN * MAIN - (pin.x - WHEEL) * (pin.x - WHEEL)))
	_place(rod["main"], x, pin, _aim(head, pin))
	_place(rod["cross"], x + 0.1 * side, head, 0.0)
	_place(rod["arm"], x, axle, a)
	var end := axle + Vector2(0.045 * cos(a) - 0.13 * sin(a), 0.045 * sin(a) + 0.13 * cos(a))      # döner kolun ucu
	var k := clampf((end.y - ECCENTRIC - LINK_AT.y) / LINK_ARM, -0.6, 0.6)
	var swing := -asin(k)
	var foot := Vector2(LINK_AT.x - LINK_ARM * cos(swing), LINK_AT.y + LINK_ARM * k)
	_place(rod["eccentric"], x, end, _aim(foot, end))
	_place(rod["link"], x + 0.045 * side, LINK_AT, swing)
	var block := LINK_AT + Vector2(0.12, -0.12 * sin(swing))
	var joint := Vector2(0.92, block.y - RADIUS)                      # ayar kolunun ön ucu
	var valve := joint + Vector2(0.06, 0.02 * (head.y + 3.17) / CRANK)
	_place(rod["radius"], x + 0.045 * side, block, _aim(joint, block))
	var foot2 := Vector2(WHEEL - 0.24, head.y)      # çapraz kafanın alt kolu
	_place(rod["lever"], x + 0.045 * side, valve, atan2(valve.y - foot2.y, valve.x - foot2.x), valve.distance_to(foot2) / LEVER)
	_place(rod["valve"], x + 0.15 * side, valve, 0.0)


static func _aim(from: Vector2, to: Vector2) -> float:
	return atan2(from.x - to.x, to.y - from.y)


static func _place(node: Node3D, x: float, at: Vector2, turn: float, long := 1.0) -> void:
	node.transform = Transform3D(Basis(Vector3.RIGHT, turn) * Basis.from_scale(Vector3(signf(x), long, 1)), Vector3(x, at.x, at.y))
