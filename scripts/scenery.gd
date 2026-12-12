extends RefCounted
## شكل الخريطة: بيوت بشبابيك وأبواب وسياج سطح، أرض رملية، نخيل، وخزانات مصفى.
## كل شي مجسم مدموج ومشترك، والنخيل كله برسمة وحدة (MultiMesh)، فما يثقل على التلفون.

const Kit := preload("res://scripts/meshkit.gd")

const WALLS := [Color(0.80, 0.72, 0.56), Color(0.74, 0.66, 0.52), Color(0.84, 0.78, 0.66), Color(0.70, 0.60, 0.48)]

## بيت عراقي: جسم، سياج سطح، شبابيك غامقة، وباب. المقاس نفسه بالضبط حتى يطابق التصادم.
static func house_mesh(s: Vector3, pal: int) -> ArrayMesh:
	var key := "house|%s|%d" % [s, pal]
	if Kit.has(key):
		return Kit.merge(key, [])
	var wall: Color = WALLS[pal]
	var trim := wall.darkened(0.18)
	var dark := Color(0.12, 0.11, 0.1)
	var h := s * 0.5
	var parts := [[Kit.box(s), Kit.at(Vector3.ZERO), wall]]
	# سياج السطح
	var t := 0.22
	parts.append([Kit.box(Vector3(s.x, 0.5, t)), Kit.at(Vector3(0, h.y + 0.25, h.z - t * 0.5)), trim])
	parts.append([Kit.box(Vector3(s.x, 0.5, t)), Kit.at(Vector3(0, h.y + 0.25, -h.z + t * 0.5)), trim])
	parts.append([Kit.box(Vector3(t, 0.5, s.z)), Kit.at(Vector3(h.x - t * 0.5, h.y + 0.25, 0)), trim])
	parts.append([Kit.box(Vector3(t, 0.5, s.z)), Kit.at(Vector3(-h.x + t * 0.5, h.y + 0.25, 0)), trim])
	# خط بين الطابقين
	parts.append([Kit.box(Vector3(s.x + 0.06, 0.12, s.z + 0.06)), Kit.at(Vector3(0, 0.0, 0)), trim])
	# شبابيك على الوجوه الأربعة، طابقين إذا البيت عالي
	var rows := [h.y * 0.45] if s.y < 5.5 else [-h.y * 0.35, h.y * 0.45]
	for face in 4:
		var along_x := face < 2
		var length: float = s.x if along_x else s.z
		var n := maxi(1, int(length / 2.3))
		for r in rows:
			for i in n:
				var off := -length * 0.5 + length * (i + 0.5) / n
				var sgn := 1.0 if face % 2 == 0 else -1.0
				var p := Vector3(off, r, sgn * (h.z + 0.02)) if along_x else Vector3(sgn * (h.x + 0.02), r, off)
				var sz := Vector3(0.75, 0.9, 0.06) if along_x else Vector3(0.06, 0.9, 0.75)
				parts.append([Kit.box(sz), Kit.at(p), dark])
	# الباب
	parts.append([Kit.box(Vector3(1.1, 2.0, 0.08)), Kit.at(Vector3(0, -h.y + 1.0, h.z + 0.03)), Color(0.32, 0.22, 0.14)])
	return Kit.merge(key, parts)

## خزان مصفى: أسطوانة، حلقة فوگ، وسلم.
static func tank_mesh(s: Vector3) -> ArrayMesh:
	var key := "tank_refinery|%s" % s
	var r: float = minf(s.x, s.z) * 0.5
	return Kit.merge(key, [] if Kit.has(key) else [
		[Kit.cyl(r, r, s.y), Kit.at(Vector3.ZERO), Color(0.72, 0.73, 0.72)],
		[Kit.cyl(r + 0.1, r + 0.1, 0.25), Kit.at(Vector3(0, s.y * 0.5 - 0.1, 0)), Color(0.5, 0.5, 0.5)],
		[Kit.cyl(r + 0.05, r + 0.05, 0.2), Kit.at(Vector3(0, 0.0, 0)), Color(0.55, 0.42, 0.3)],
		[Kit.box(Vector3(0.12, s.y, 0.5)), Kit.at(Vector3(r + 0.08, 0, 0)), Color(0.35, 0.35, 0.35)],
	])

## الأرض: رمل بتدرجات (ضوضاء) بدل لون واحد.
static func ground_material(base: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	var nz := FastNoiseLite.new()
	nz.frequency = 0.012
	nz.fractal_octaves = 4
	nt.noise = nz
	var ramp := Gradient.new()
	ramp.set_color(0, base.darkened(0.12))
	ramp.set_color(1, base.lightened(0.1))
	nt.color_ramp = ramp
	m.albedo_texture = nt
	m.uv1_scale = Vector3(6, 6, 6)
	m.roughness = 1.0
	return m

## نخيل مبعثر (رسمة وحدة للكل). blocked: دالة ترجع true إذا المكان مشغول.
static func palms(parent: Node3D, count: int, blocked: Callable) -> void:
	var trunk := Color(0.42, 0.32, 0.2)
	var leaf := Color(0.28, 0.42, 0.18)
	var parts := [[Kit.cyl(0.16, 0.24, 6.0), Kit.at(Vector3(0, 3.0, 0)), trunk]]
	for i in 7:
		var a := TAU * i / 7.0
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.55)
		parts.append([Kit.box(Vector3(0.5, 0.06, 2.6)), Transform3D(b, Vector3(0, 6.0, 0) + b * Vector3(0, 0, 1.2)), leaf])
	var mesh := Kit.merge("palm", parts)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var xs := []
	var tries := 0
	while xs.size() < count and tries < count * 20:
		tries += 1
		var p := Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))
		if not blocked.call(p):
			xs.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.2)), p))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	parent.add_child(mi)
