extends RefCounted
## Haydarpaşa'da bekleyen araba: sefer bitince binilir, eve gidilir.

const U = preload("res://scripts/util.gd")

const LIFT := 0.2                # otururken göz bu kadar yukarıda
const DOOR := Vector3(0.78, 0.95, 0.15)      # binerken bakılan yer (arabanın kendi yönünde)
## Oturma yerleri: önce direksiyon, sonra yanı ve arkalar.
const SEATS := [Vector3(-0.34, 0, 0.1), Vector3(0.34, 0, 0.1), Vector3(-0.36, 0, 1.12), Vector3(0.36, 0, 1.12), Vector3(0.0, 0, 1.12), Vector3(0.0, 0, 0.62)]


## Burnu -z yönünde, tekerlekleri y=0'da duran üstü körüklü araba.
static func build(parent: Node3D, at: Vector3, turn: float) -> Node3D:
	var car := U.node(parent, at)
	car.rotation.y = turn
	var paint := U.mat(Color(0.05, 0.16, 0.11), 0.3, 0.3)
	var black := U.mat(Color(0.03, 0.03, 0.035), 0.45, 0.2)
	var brass := U.mat(Color(0.85, 0.62, 0.22), 0.3, 0.85)
	var leather := U.mat(Color(0.3, 0.13, 0.07), 0.6)
	var canvas := U.mat(Color(0.2, 0.17, 0.12), 1.0)
	var wood := U.mat(Color(0.45, 0.27, 0.12), 0.6)
	var flat := Vector3(0, 0, PI / 2)
	# Şasi, basamaklar
	U.box(car, Vector3(1.0, 0.1, 3.3), Vector3(0, 0.42, 0), black)
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.26, 0.04, 1.5), Vector3(0.8 * side, 0.36, 0.1), black)
		U.box(car, Vector3(0.28, 0.02, 1.5), Vector3(0.8 * side, 0.345, 0.1), brass)
		# Çamurluklar
		for z: float in [-1.28, 1.32]:
			for i in 7:
				var a := lerpf(-1.25, 1.25, i / 6.0)
				U.box(car, Vector3(0.27, 0.025, 0.23), Vector3(0.74 * side, 0.4 + cos(a) * 0.47, z + sin(a) * 0.47), black, Vector3(a, 0, 0))
			# Tekerlekler
			var hub := Vector3(0.74 * side, 0.38, z)
			U.cyl(car, 0.06, 0.18, hub, brass, flat)
			for i in 6:
				U.box(car, Vector3(0.035, 0.66, 0.04), hub, wood, Vector3(PI * i / 6.0, 0, 0))
			for i in 18:
				var a := TAU * i / 18.0
				U.box(car, Vector3(0.1, 0.075, 0.14), hub + Vector3(0, cos(a) * 0.34, sin(a) * 0.34), black, Vector3(a, 0, 0))
		# Gövde yanı, kapı çizgileri, kol
		U.box(car, Vector3(0.05, 0.5, 2.1), Vector3(0.62 * side, 0.7, 0.62), paint)
		U.box(car, Vector3(0.07, 0.03, 2.1), Vector3(0.62 * side, 0.96, 0.62), brass)
		for z: float in [-0.2, 0.52, 1.24]:
			U.box(car, Vector3(0.012, 0.46, 0.012), Vector3(0.648 * side, 0.7, z), black)
		for z: float in [0.36, 1.08]:
			U.box(car, Vector3(0.03, 0.02, 0.11), Vector3(0.66 * side, 0.84, z), brass)
		# Farlar
		U.cyl(car, 0.13, 0.16, Vector3(0.42 * side, 0.85, -1.72), brass, Vector3(PI / 2, 0, 0))
		U.cyl(car, 0.11, 0.02, Vector3(0.42 * side, 0.85, -1.81), U.glow(Color(1.0, 0.85, 0.5), 2.2), Vector3(PI / 2, 0, 0))
		# Körük direkleri
		U.box(car, Vector3(0.03, 0.95, 0.03), Vector3(0.6 * side, 1.44, -0.4), brass, Vector3(0.12, 0, 0))
		U.box(car, Vector3(0.03, 0.95, 0.03), Vector3(0.6 * side, 1.44, 1.6), black)
	# Motor kaputu, ızgara
	U.box(car, Vector3(0.78, 0.46, 1.1), Vector3(0, 0.74, -1.02), paint)
	U.box(car, Vector3(0.6, 0.08, 1.1), Vector3(0, 1.0, -1.02), paint)
	U.box(car, Vector3(0.84, 0.6, 0.07), Vector3(0, 0.78, -1.6), brass)
	U.box(car, Vector3(0.7, 0.48, 0.02), Vector3(0, 0.77, -1.64), black)
	for i in 6:
		U.box(car, Vector3(0.012, 0.48, 0.012), Vector3(-0.28 + i * 0.112, 0.77, -1.655), brass)
	U.box(car, Vector3(1.24, 0.5, 0.05), Vector3(0, 0.72, -0.46), wood)      # ön panel
	U.box(car, Vector3(1.24, 0.5, 0.06), Vector3(0, 0.72, 1.68), paint)      # arka
	U.box(car, Vector3(1.24, 0.04, 2.1), Vector3(0, 0.45, 0.62), black)      # taban
	# Cam çerçevesi
	U.box(car, Vector3(1.24, 0.03, 0.03), Vector3(0, 1.0, -0.46), brass)
	U.box(car, Vector3(1.24, 0.03, 0.03), Vector3(0, 1.62, -0.42), brass)
	# Koltuklar
	for z: float in [0.1, 1.12]:
		U.box(car, Vector3(1.14, 0.2, 0.5), Vector3(0, 0.56, z), leather)
		U.box(car, Vector3(1.14, 0.5, 0.1), Vector3(0, 0.86, z + 0.3), leather, Vector3(0.12, 0, 0))
	# Direksiyon
	var wheel := U.node(car, Vector3(-0.34, 1.02, -0.22))
	wheel.rotation.x = 0.7
	U.cyl(wheel, 0.015, 0.4, Vector3(0, -0.2, 0), brass)
	for i in 14:
		var a := TAU * i / 14.0
		U.box(wheel, Vector3(0.03, 0.025, 0.09), Vector3(cos(a) * 0.18, 0, sin(a) * 0.18), wood, Vector3(0, -a, 0))
	for a: float in [0.0, PI / 2]:
		U.box(wheel, Vector3(0.36, 0.012, 0.02), Vector3.ZERO, brass, Vector3(0, a, 0))
	# Körük ve arka stepne
	U.box(car, Vector3(1.34, 0.05, 2.2), Vector3(0, 1.93, 0.62), canvas)
	U.box(car, Vector3(1.34, 0.95, 0.04), Vector3(0, 1.46, 1.72), canvas)
	for i in 16:
		var a := TAU * i / 16.0
		U.box(car, Vector3(0.14, 0.075, 0.1), Vector3(cos(a) * 0.3, 0.8 + sin(a) * 0.3, 1.78), black, Vector3(0, 0, a + PI / 2))
	return car
