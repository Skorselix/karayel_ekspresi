extends Node3D
## Buharlı vinç: vagonları ve yükleri kaldırır. Yan hattıyla birlikte Haydarpaşa'da ve öteki duraklarda durur.

const U = preload("res://scripts/util.gd")

const SIDE_X := -5.2             # kaldırılacak şeyin beklediği yan hat
const CRANE_X := -9.8            # vincin kendi hattı
const BOOM := 13.0

var track
var at := 0.0                    # hattaki yeri
var _jib: Node3D
var _rope: MeshInstance3D
var _hook: Node3D
var _slings: Node3D
var _flood: OmniLight3D
var _steam: CPUParticles3D


func setup(the_track, train) -> void:
	track = the_track
	var red := U.mat(Color(0.62, 0.1, 0.07), 0.5, 0.2)
	var iron := U.mat(Color(0.16, 0.16, 0.18), 0.5, 0.5)
	var brass := U.mat(Color(0.85, 0.65, 0.22), 0.35, 0.85)
	U.box(self, Vector3(3.4, 0.35, 6.4), Vector3(0, 1.0, 0), iron)
	for z: float in [-2.4, -1.2, 1.2, 2.4]:
		for x: float in [-1.3, 1.3]:
			U.cyl(self, 0.42, 0.14, Vector3(x, 0.77, z), iron, Vector3(0, 0, PI / 2), -1.0, 18)
	U.cyl(self, 1.2, 0.3, Vector3(0, 1.3, 0), iron, Vector3.ZERO, -1.0, 24)
	U.box(self, Vector3(4.2, 0.25, 2.6), Vector3(-0.4, 1.55, 0), red)
	U.box(self, Vector3(1.5, 1.7, 1.9), Vector3(1.0, 2.5, 0), red)      # vinççi kabini
	U.box(self, Vector3(1.52, 0.6, 1.5), Vector3(1.0, 2.8, 0), U.mat(Color(0.12, 0.16, 0.22), 0.1, 0.3))
	U.box(self, Vector3(1.8, 0.1, 2.2), Vector3(1.0, 3.4, 0), iron)
	U.cyl(self, 0.62, 1.9, Vector3(-1.4, 2.6, 0.5), iron, Vector3.ZERO, -1.0, 20)      # dik kazan
	U.cyl(self, 0.64, 0.08, Vector3(-1.4, 3.2, 0.5), brass, Vector3.ZERO, -1.0, 20)
	U.cyl(self, 0.16, 0.8, Vector3(-1.4, 3.9, 0.5), iron)
	U.cyl(self, 0.35, 1.6, Vector3(-0.3, 2.2, 0), brass, Vector3(PI / 2, 0, 0), -1.0, 16)      # halat tamburu
	U.sphere(self, 0.14, Vector3(1.8, 3.6, 0.8), U.glow(Color(1.0, 0.8, 0.45), 2.4))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(5.5, 8.0, 0)
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 9.0
	lamp.omni_range = 24.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	add_child(lamp)
	_flood = OmniLight3D.new()      # iş sürerken peron tarafından aydınlatır
	_flood.position = Vector3(13.2, 7.5, -5.0)
	_flood.light_color = Color(1.0, 0.88, 0.68)
	_flood.light_energy = 6.0
	_flood.omni_range = 19.0
	_flood.visible = false
	add_child(_flood)
	U.bake(self)
	_jib = U.node(self, Vector3(1.4, 1.7, 0))      # bom: +x yönünde uzanır, z ekseninde kalkar
	for y: float in [-0.28, 0.28]:
		for z: float in [-0.4, 0.4]:
			U.box(_jib, Vector3(BOOM, 0.09, 0.09), Vector3(BOOM / 2.0, y, z), red)
	for i in 13:
		var x := 0.5 + i * 1.0
		for z: float in [-0.4, 0.4]:
			U.box(_jib, Vector3(1.15, 0.05, 0.05), Vector3(x, 0, z), red, Vector3(0, 0, 0.5 if i % 2 else -0.5))
		U.box(_jib, Vector3(0.05, 0.05, 0.8), Vector3(x, 0.28, 0), red)
		U.box(_jib, Vector3(0.05, 0.05, 0.8), Vector3(x, -0.28, 0), red)
	U.cyl(_jib, 0.3, 0.3, Vector3(BOOM, 0, 0), brass, Vector3(PI / 2, 0, 0), -1.0, 18)
	U.bake(_jib)
	_rope = U.cyl(self, 0.035, 1.0, Vector3.ZERO, iron, Vector3.ZERO, -1.0, 6)
	_hook = U.node(self)
	U.box(_hook, Vector3(0.3, 0.4, 0.5), Vector3(0, 0.2, 0), brass)
	U.box(_hook, Vector3(0.12, 0.12, 7.0), Vector3(0, -0.05, 0), iron)
	U.bake(_hook)
	_slings = U.node(_hook)
	for z: float in [-3.4, 3.4]:
		for side: float in [-1.0, 1.0]:
			U.cyl(_slings, 0.025, 4.0, Vector3(0.8 * side, -1.9, z), iron, Vector3(0, 0, 0.42 * side), -1.0, 6)
	U.bake(_slings)
	_steam = train._particles(self, Vector3(-1.2, 3.6, 1.4), 24, 1.6, Color(0.9, 0.9, 0.92, 0.6), 0.16)
	_steam.emitting = false


## Vinci yerleştirir. offset: hattaki yeri, tip: bom ucunun trene göre x'i, hook_y: kancanın yüksekliği, slings: halatlar gergin mi, size: kaldırılanın boyu (1: vagon)
func pose(offset: float, tip: float, hook_y: float, slings: bool = false, size: float = 1.0) -> void:
	at = offset
	transform = track.transform_at(offset).translated_local(Vector3(CRANE_X, 0, 0))
	var reach := maxf(tip - CRANE_X - _jib.position.x, 1.0)
	var angle := acos(clampf(reach / BOOM, -1.0, 1.0))
	_jib.rotation.z = angle
	var end := _jib.position + Vector3(cos(angle), sin(angle), 0) * BOOM
	var y := hook_y if hook_y > 0.0 else end.y - 2.5
	_hook.position = Vector3(end.x, y, 0)
	_hook.scale = Vector3(1, 1, size)
	_rope.position = Vector3(end.x, (end.y + y + 0.4) / 2.0, 0)
	(_rope.mesh as CylinderMesh).height = maxf(end.y - y - 0.4, 0.1)
	_slings.visible = slings


## Boşta durur: bomu yan hattın üstünde.
func rest(offset: float) -> void:
	pose(offset, SIDE_X + 0.8, 0.0)


## Çalışırken buharı tüter, ışığı yanar.
func work(on: bool, light: bool = false) -> void:
	_steam.emitting = on
	_flood.visible = on or light


## Vagonların geldiği yan hat ve vincin kendi rayları (trenin solunda, geride).
static func rails(track, parent: Node, center: float, lines: Array, back: float) -> void:
	var steel: StandardMaterial3D = U.mat(Color(0.42, 0.42, 0.45), 0.36, 0.8)
	var gravel: StandardMaterial3D = U.mat(Color(0.45, 0.42, 0.38), 0.99)
	for x: float in lines:
		var gauge := 0.75 if x == SIDE_X else 1.3
		var from: float = center - back
		var to := center + 24.0      # ön vagonların da yanına kadar
		var rails: Array = []
		for side: float in [-gauge, gauge]:
			var at: float = x + side
			rails.append([Vector2(at - 0.05, 0.2), Vector2(at - 0.05, 0.35), Vector2(at + 0.05, 0.35), Vector2(at + 0.05, 0.2)])
		track._extrude([[Vector2(x - gauge - 1.0, 0.0), Vector2(x - gauge - 0.6, 0.1), Vector2(x + gauge + 0.6, 0.1), Vector2(x + gauge + 1.0, 0.0)]], gravel, from, to, 10.0, 260.0, -1, parent)
		track._extrude(rails, steel, from, to, 6.0, 260.0, -1, parent)
		var sleeper := BoxMesh.new()
		sleeper.size = Vector3(gauge * 2.0 + 0.9, 0.1, 0.24)
		var list: Array = []
		for k in int((to - from) / 0.9):
			var t: Transform3D = track.transform_at(from + k * 0.9)
			t.origin += t.basis.x * x + Vector3(0, 0.15, 0)
			list.append(t)
		track._multimesh(sleeper, U.mat(Color(0.28, 0.18, 0.1), 1.0), list, 200.0, false, parent)
