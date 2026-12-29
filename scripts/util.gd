extends RefCounted
## Basit 3D parçalar (kutu, silindir, küre, yazı) üretmek için yardımcılar.

static var _mats: Dictionary = {}


static func mat(color: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [color.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func glow(color: Color, energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Yağmur damlaları süzülen cam. wiped: silecek çalışıyorsa 1 (ön camlar).
const GLASS := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform float wiped = 0.0;
varying vec3 at;
varying vec3 facing;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float drops(vec2 uv, float size, float t) {
	vec2 g = uv * vec2(size, size * 0.55);
	float column = hash(vec2(floor(g.x), 3.0));
	g.y += t * (0.25 + column * 1.3);
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = hash(id);
	float x = f.x - (r - 0.5) * 0.6;
	float bead = smoothstep(0.15, 0.03, length(vec2(x, (f.y + 0.25) * 0.7))) * 0.8;
	float trail = smoothstep(0.07, 0.0, abs(x)) * smoothstep(-0.25, 0.0, f.y) * (0.5 - f.y);
	return (bead + trail) * step(0.5, r);
}
void vertex() { at = VERTEX; facing = NORMAL; }
void fragment() {
	vec2 uv = abs(facing.x) > 0.5 ? at.zy : at.xy;
	float d = drops(uv, 19.0, TIME) + drops(uv + 7.3, 34.0, TIME * 1.5) * 0.7;
	d = clamp(d, 0.0, 1.0) * (1.0 - wiped * 0.93);
	float mist = mix(0.16, 0.05, wiped);
	ALBEDO = vec3(0.62, 0.72, 0.82);
	EMISSION = vec3(0.07, 0.09, 0.12) * d;
	ROUGHNESS = 0.15;
	ALPHA = mist + d * 0.42;
}
"""


static func glass() -> Material:
	return _wet("glass_wet")


## Kabinin ön camları: silecekler bunu temizler.
static func front_glass() -> ShaderMaterial:
	return _wet("glass_front")


static func _wet(key: String) -> ShaderMaterial:
	if not _mats.has(key):
		if not _mats.has("glass_shader"):
			var shader := Shader.new()
			shader.code = GLASS
			_mats["glass_shader"] = shader
		var m := ShaderMaterial.new()
		m.shader = _mats["glass_shader"]
		_mats[key] = m
	return _mats[key]


## Vagon içi kapıların kuru camı.
static func dry_glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.86, 0.95, 0.12)
		m.roughness = 0.05
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats["glass"] = m
	return _mats["glass"]


static func node(parent: Node, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


static func mesh(parent: Node, m: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box(parent: Node, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent, m, pos, material, rot)


static func cyl(parent: Node, radius: float, height: float, pos: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO, top_radius: float = -1.0, segments: int = 20) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return mesh(parent, m, pos, material, rot)


static func sphere(parent: Node, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 14
	m.rings = 8
	return mesh(parent, m, pos, material)


static func label(parent: Node, text: String, pos: Vector3, pixel: float = 0.003,
		rot: Vector3 = Vector3.ZERO, color: Color = Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = rot
	l.pixel_size = pixel
	l.modulate = color
	l.font_size = 32
	l.outline_size = 8
	parent.add_child(l)
	return l


# ---------------------------------------------------------------- hız: parçaları birleştirme

## Aynı düğüme bağlı sabit parçaları tek mesh'te toplar (binlerce çizim yerine birkaç tane).
## Alt düğümler (kapı, tekerlek, kol...) kendi içinde birleşir, yani ayrı hareket etmeye devam eder.
## keep: tek başına kalması gereken parçalar. shadow: birleşen parçalar gölge düşürsün mü.
static func bake(parent: Node, keep: Array = [], shadow: bool = true) -> void:
	var groups := {}
	for child in parent.get_children():
		if child is MeshInstance3D and not keep.has(child) and child.get_child_count() == 0 \
				and child.mesh is PrimitiveMesh and child.material_override != null:
			var m := child.material_override as StandardMaterial3D
			var plain: bool = m != null and not m.emission_enabled and m.albedo_texture == null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			var key: Variant = child.material_override
			if plain:
				key = "metal" if m.metallic > 0.3 else "mat"
			if not groups.has(key):
				groups[key] = []
			groups[key].append(child)
		elif child is Node3D and not (child is MeshInstance3D):
			bake(child, keep, shadow)
	for key in groups:
		_merge(parent, groups[key], key, shadow)


static func _merge(parent: Node, parts: Array, key: Variant, shadow: bool) -> void:
	var plain := key is String
	if parts.size() < 2 and not plain:
		return
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: MeshInstance3D in parts:
		var arrays: Array = (part.mesh as PrimitiveMesh).get_mesh_arrays()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var base := verts.size()
		verts.append_array(part.transform * v)
		normals.append_array(Transform3D(part.basis.inverse().transposed(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var c := PackedColorArray()
		c.resize(v.size())
		c.fill((part.material_override as StandardMaterial3D).albedo_color if plain else Color.WHITE)
		colors.append_array(c)
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
		parent.remove_child(part)
		part.free()
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh_data := ArrayMesh.new()
	mesh_data.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_data
	if plain:
		mi.material_override = _painted(key == "metal")
	else:
		mi.material_override = key
	if not shadow or (key is Material):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Rengini köşelerden alan ortak malzeme.
static func _painted(metal: bool) -> StandardMaterial3D:
	var name := "painted_metal" if metal else "painted"
	if not _mats.has(name):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.4 if metal else 0.8
		m.metallic = 0.7 if metal else 0.0
		_mats[name] = m
	return _mats[name]
