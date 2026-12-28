extends Node3D
## Gece fırtınası: sis, yoğun yağmur, şimşek. ("flashed" sinyali gök gürültüsünü çalar.)

const U = preload("res://scripts/util.gd")
const Builder = preload("res://scripts/train_builder.gd")

# --- Ayarlar ---
const FOG := 0.03                    # sis yoğunluğu (büyüdükçe görüş azalır)
const DROPS := 1500                   # yağmur damlası sayısı
const FLASH_EVERY := Vector2(9.0, 26.0)   # şimşek aralığı (sn)
const NIGHT := Color(0.035, 0.045, 0.062)
const BOX := Vector3(26.0, 13.0, 30.0)    # yağmurun oyuncu çevresindeki hacmi

const RAIN := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fall = 0.0;
uniform float travel = 0.0;
uniform float speed = 0.0;
uniform float player_s = 0.0;
uniform float train_length = 60.0;
uniform float gaps[10];         // vagon aralarının başladığı yer: orada çatı yok
uniform float gap_size = 2.4;
uniform vec2 open_car = vec2(-1000.0);   // üstü açık yük vagonu
uniform vec2 tall_cars[3];   // iki katlı vagonlar
uniform float glow = 0.12;
uniform bool in_train = true;
uniform vec4 roofs[3];         // istasyondaki çatılar: x0, x1, s0, s1
uniform vec3 box = vec3(26.0, 13.0, 30.0);
void vertex() {
	vec3 p = VERTEX;
	p.y = mod(p.y - fall * (0.85 + UV2.x * 0.3), box.y);
	p.z = mod(p.z + travel, box.z) - box.z * 0.5;
	bool hide = false;
	if (in_train) {
		float s = player_s + p.z;
		float half_width = s < 6.2 ? 1.08 : 1.62;
		bool tall = (s > tall_cars[0].x && s < tall_cars[0].y) || (s > tall_cars[1].x && s < tall_cars[1].y) || (s > tall_cars[2].x && s < tall_cars[2].y);
		float roof = s < 6.2 ? 3.4 : (tall ? 6.3 : 3.95);
		hide = s > -0.1 && s < train_length && abs(p.x) < half_width && p.y < roof;
		for (int i = 0; i < 10; i++) {
			if (s > gaps[i] && s < gaps[i] + gap_size) hide = false;
		}
		if (s > open_car.x && s < open_car.y) hide = false;
	}
	for (int i = 0; i < 3; i++) {
		float at = player_s + p.z;
		if (p.x > roofs[i].x && p.x < roofs[i].y && at > roofs[i].z && at < roofs[i].w && p.y < 8.0) hide = true;
	}
	vec3 dir = normalize(vec3(0.06, -1.0, speed / 15.0));
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
	vec3 side = normalize(cross(dir, eye - p));
	VERTEX = hide ? vec3(0.0, -500.0, 0.0) : p + side * (UV.x - 0.5) * 0.014 - dir * UV.y * 0.55;
}
void fragment() {
	ALBEDO = vec3(0.62, 0.72, 0.85);
	ALPHA = glow * (1.0 - UV.y * 0.7);
}
"""

signal flashed

var enabled := true          # şimşek çaksın mı (test için kapatılabilir)
var env: Environment
var moon: DirectionalLight3D

var _rain: MeshInstance3D
var _mat: ShaderMaterial
var _bolt: MeshInstance3D
var _fall := 0.0
var _travel := 0.0
var _next := 8.0
var _flash := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_density = FOG
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 38, 0)
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 45.0
	moon.shadow_bias = 0.12
	moon.shadow_normal_bias = 2.5
	add_child(moon)
	_make_rain()
	_bolt = MeshInstance3D.new()
	var white := U.glow(Color(0.85, 0.9, 1.0), 3.0)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.disable_fog = true
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt.material_override = white
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_light_up(0.0)


func _make_rain() -> void:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for i in DROPS:
		var p := Vector3(_rng.randf_range(-0.5, 0.5) * BOX.x, _rng.randf() * BOX.y, _rng.randf() * BOX.z)
		var r := _rng.randf()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(p)
			uv.append(corner)
			uv2.append(Vector2(r, 0))
		for k in [0, 1, 2, 0, 2, 3]:
			index.append(i * 4 + k)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var shader := Shader.new()
	shader.code = RAIN
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("box", BOX)
	_rain = MeshInstance3D.new()
	_rain.mesh = m
	_rain.material_override = _mat
	_rain.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 30, 60))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)


## 0: karanlık, 1: şimşeğin en parlak anı
func _light_up(k: float) -> void:
	var sky := NIGHT.lerp(Color(0.42, 0.48, 0.62), k)
	env.background_color = sky
	env.fog_light_color = sky
	env.ambient_light_color = Color(0.45, 0.55, 0.8)
	env.ambient_light_energy = 0.1 + k * 0.7
	moon.light_energy = 0.1 + k * 1.1
	_mat.set_shader_parameter("glow", 0.13 + k * 0.4)


func strike() -> void:
	_flash = 1.0
	_next = _rng.randf_range(FLASH_EVERY.x, FLASH_EVERY.y)
	_draw_bolt()
	flashed.emit()


## Uzakta zikzaklı bir yıldırım.
func _draw_bolt() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var a := camera.global_rotation.y + _rng.randf_range(-0.7, 0.7)
	var base := camera.global_position + Vector3(-sin(a), 0, -cos(a)) * 170.0
	var side := Vector3(cos(a), 0, -sin(a))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := Vector3(base.x, 95.0, base.z)
	for i in 11:
		var q := p + side * _rng.randf_range(-9.0, 9.0) + Vector3(0, -9.0, 0)
		var w := side * lerpf(0.9, 0.3, i / 11.0)
		for v: Vector3 in [p - w, p + w, q + w, p - w, q + w, q - w]:
			st.add_vertex(v)
		p = q
	_bolt.mesh = st.commit()


func update(delta: float, train, player) -> void:
	_fall = fposmod(_fall + delta * 15.0, BOX.y * 200.0)
	_travel = fposmod(_travel + train.speed * delta, BOX.z)
	_mat.set_shader_parameter("fall", _fall)
	_mat.set_shader_parameter("travel", _travel)
	_mat.set_shader_parameter("speed", train.speed)
	_mat.set_shader_parameter("player_s", player.pos.y)
	_mat.set_shader_parameter("train_length", train.total_length)
	var gaps := PackedFloat32Array(train.joints.map(func(j): return j["from"]))
	while gaps.size() < 10:
		gaps.append(-1000.0)
	_mat.set_shader_parameter("gaps", gaps)
	var tall := PackedVector2Array()      # ikinci katı olan vagonlar
	for c: Dictionary in train.cars:
		if c.get("id", "") == "yuk":
			_mat.set_shader_parameter("open_car", Vector2(c["start"], float(c["start"]) + float(c["length"])))
		elif train.tall(c.get("tag", "")):
			tall.append(Vector2(c["start"], float(c["start"]) + float(c["length"])))
	while tall.size() < 3:
		tall.append(Vector2(-1000.0, -1000.0))
	_mat.set_shader_parameter("tall_cars", tall)
	_mat.set_shader_parameter("roofs", train.roofs)
	_mat.set_shader_parameter("gap_size", train.GAP)
	_mat.set_shader_parameter("in_train", not player.outside)
	if player.outside:
		var xf: Transform3D = train.walker_transform(0.0, train.total_length / 2.0, 0.0)
		_rain.global_transform = Transform3D(xf.basis, player.camera.global_position - Vector3(0, 6.0, 0))
	else:
		_rain.global_transform = train.walker_transform(0.0, player.pos.y, 0.0)

	if enabled:
		_next -= delta
		if _next <= 0.0:
			strike()
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 1.25, 0.0)
		# iki kısa çakış
		var k := maxf(_flash - 0.72, 0.0) * 3.4 + (0.75 * maxf(1.0 - absf(_flash - 0.5) * 6.0, 0.0))
		_light_up(clampf(k, 0.0, 1.0))
		_bolt.visible = _flash > 0.8 or (_flash > 0.42 and _flash < 0.58)
