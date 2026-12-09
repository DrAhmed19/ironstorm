extends RefCounted
## الخريطة: أرض، مقرّين، خمس نقاط سيطرة، جدران (غطاء ثقيل)، أسيجة (غطاء خفيف)، وبنايات.
## كل شي معكوس حول النص حتى الطرفين متساويين.

const HEAVY := Color(0.66, 0.6, 0.42)
const LIGHT := Color(0.45, 0.32, 0.2)
const HOUSE := Color(0.62, 0.58, 0.5)

static func build(g) -> void:
	g.block(Vector3(0, -0.5, 0), Vector3(130, 1, 130), Color(0.56, 0.5, 0.36), "")
	for s in 2:
		g.make_struct("hq", s, g.hq_pos[s])
	g.make_point(Vector3.ZERO)
	for p in [Vector3(-28, 0, -8), Vector3(-12, 0, 30)]:
		g.make_point(p)
		g.make_point(-p)
	for p in g.points:
		var c: Vector3 = p.pos
		_line(g, c.x, c.z - 4.5, true, 4.0, "heavy")
		_line(g, c.x, c.z + 4.5, true, 4.0, "heavy")
		_line(g, c.x - 4.5, c.z, false, 4.0, "light")
		_line(g, c.x + 4.5, c.z, false, 4.0, "light")
	# [x, z, على محور x؟, الطول, النوع]
	for w in [[-20, 14, true, 6, "heavy"], [-38, 4, false, 6, "light"], [-24, 40, true, 6, "heavy"],
			[-14, -12, false, 6, "light"], [-34, -22, true, 5, "heavy"], [-30, 30, false, 5, "light"],
			[-6, 16, true, 5, "light"], [-40, 40, true, 4, "heavy"]]:
		_line(g, w[0], w[1], w[2], w[3], w[4])
		_line(g, -w[0], -w[1], w[2], w[3], w[4])
	for b in [[-18, 8, 7, 6, 7], [-36, 18, 6, 5, 9], [8, 18, 6, 6, 6], [-4, 44, 8, 5, 5], [-46, -10, 7, 5, 6]]:
		for sgn in [1, -1]:
			g.block(Vector3(b[0] * sgn, b[3] * 0.5, b[1] * sgn), Vector3(b[2], b[3], b[4]), HOUSE, "")

static func _line(g, x: float, z: float, along_x: bool, length: float, kind: String) -> void:
	var h := 0.9 if kind == "heavy" else 0.6
	var t := 0.5 if kind == "heavy" else 0.15
	var size := Vector3(length, h, t) if along_x else Vector3(t, h, length)
	g.block(Vector3(x, h * 0.5, z), size, HEAVY if kind == "heavy" else LIGHT, kind)
