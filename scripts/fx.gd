extends MeshInstance3D
## المؤثرات: خطوط الرصاص، علامات الغطاء، الانفجارات، والقنابل الطايرة.

const KIND_COL := {"heavy": Color(0.3, 1.0, 0.4), "light": Color(1.0, 0.85, 0.2), "": Color(1, 1, 1)}

var game
var im: ImmediateMesh
var tracers: Array = []
var marks: Array = []
var booms: Array = []
var nades: Array = []
## أصوات المعركة: مجموعة مشغلات ثابتة، وكل نوع ما يتكرر أسرع من حد معين حتى ما يصير ضجيج.
const Assets := preload("res://scripts/assets.gd")
var voices: Array = []
var voice_i := 0
var last_snd := {}
var rockets: Array = []
## أقل وقت بين صوتين من نفس النوع (ملي ثانية)
const GAP := {"shot": 45, "rifle": 45, "mg": 35, "step": 40, "pain": 350, "yell": 2200, "reload": 150}

func setup(g) -> void:
	game = g
	for i in 16:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = 140.0
		p.bus = "Master"
		game.add_child(p)
		voices.append(p)
	im = ImmediateMesh.new()
	mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sound(kind: String, p: Vector3, db := 0.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(last_snd.get(kind, 0)) < GAP.get(kind, 90):
		return
	var st := Assets.sound(kind)
	if st == null:
		return
	last_snd[kind] = now
	var v: AudioStreamPlayer3D = voices[voice_i]
	voice_i = (voice_i + 1) % voices.size()
	v.stream = st
	v.global_position = p
	v.volume_db = db + randf_range(-2.0, 1.0)
	v.pitch_scale = randf_range(0.92, 1.08)
	v.play()

func tracer(a: Vector3, b: Vector3) -> void:
	tracers.append({"a": a, "b": b, "t": 0.0})

## دائرة مكان الجندي: أخضر غطاء ثقيل، أصفر خفيف، أبيض بدون غطاء.
func mark(p: Vector3, kind: String) -> void:
	marks.append({"p": p, "t": 0.0, "c": KIND_COL[kind], "big": false})

func ping(p: Vector3) -> void:
	marks.append({"p": p, "t": 0.0, "c": Color(1, 1, 1), "big": true})

func boom(p: Vector3, r := 4.5) -> void:
	booms.append({"p": p, "t": 0.0, "r": r})
	if r >= 2.0:
		sound("boom", p, 2.0 if r > 4.0 else -2.0)

## صاروخ آر بي جي: يطير خط مستقيم، ولما يوصل ينادي cb.
func rocket(a: Vector3, b: Vector3, cb: Callable, proj: Node3D = null) -> void:
	var mi: Node3D = proj
	if mi == null:
		var bx := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, 0.6)
		bx.mesh = bm
		bx.material_override = game.smat(Color(1.0, 0.55, 0.15), true)
		mi = bx
	game.add_child(mi)
	mi.position = a
	if a.distance_to(b) > 0.1:
		mi.look_at_from_position(a, b, Vector3.UP)
	rockets.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.12, a.distance_to(b) / 75.0), "mi": mi, "cb": cb})

func grenade(a: Vector3, b: Vector3, side: int) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	mi.mesh = sm
	mi.material_override = game.smat(Color(0.1, 0.15, 0.1))
	game.add_child(mi)
	nades.append({"a": a, "b": b, "t": 0.0, "mi": mi, "side": side})

func _process(delta: float) -> void:
	for n in nades.duplicate():
		n.t += delta / 1.1
		var p: Vector3 = n.a.lerp(n.b, minf(n.t, 1.0))
		p.y += sin(PI * minf(n.t, 1.0)) * 4.0
		n.mi.position = p
		if n.t >= 1.0:
			nades.erase(n)
			n.mi.queue_free()
			game.explode(n.b, n.side)
	for rk in rockets.duplicate():
		rk.t += delta / rk.dur
		rk.mi.position = rk.a.lerp(rk.b, minf(rk.t, 1.0))
		tracers.append({"a": rk.a.lerp(rk.b, maxf(0.0, rk.t - 0.25)), "b": rk.mi.position, "t": 0.6})
		if rk.t >= 1.0:
			rockets.erase(rk)
			rk.mi.queue_free()
			rk.cb.call()
	im.clear_surfaces()
	if game.cam_rig == null:
		return
	var cpos: Vector3 = game.cam_rig.cam.global_position
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for tr in tracers.duplicate():
		tr.t += delta / 0.12
		if tr.t > 1.35:
			tracers.erase(tr)
			continue
		var h: Vector3 = tr.a.lerp(tr.b, minf(tr.t, 1.0))
		var tl: Vector3 = tr.a.lerp(tr.b, clampf(tr.t - 0.35, 0.0, 1.0))
		var sd := (h - tl).cross(cpos - h).normalized() * 0.05
		_quad(v, c, tl - sd, tl + sd, h + sd, h - sd, Color(1.0, 0.85, 0.4, 0.95))
	for mk in marks.duplicate():
		mk.t += delta / (0.8 if mk.big else 1.6)
		if mk.t > 1.0:
			marks.erase(mk)
			continue
		var r0: float = 0.6 + mk.t * 1.4 if mk.big else 0.42
		var r1: float = r0 + (0.18 if mk.big else 0.14)
		var cc: Color = mk.c
		cc.a = 1.0 - mk.t * mk.t
		_ring(v, c, mk.p + Vector3(0, 0.08, 0), r0, r1, cc)
	for bm in booms.duplicate():
		bm.t += delta / 0.5
		if bm.t > 1.0:
			booms.erase(bm)
			continue
		var br: float = bm.r * sqrt(bm.t)
		var bc := Color(1.0, 0.6 - 0.35 * bm.t, 0.1, 0.85 * (1.0 - bm.t))
		var o: Vector3 = bm.p + Vector3(0, 0.15, 0)
		var top: Vector3 = o + Vector3(0, 2.2 * (1.0 - bm.t), 0)
		for i in 24:
			var a0 := TAU * i / 24.0
			var a1 := TAU * (i + 1) / 24.0
			_quad(v, c, top, o + Vector3(cos(a0), 0, sin(a0)) * br, o + Vector3(cos(a1), 0, sin(a1)) * br, top, bc)
	if v.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		im.surface_set_color(c[i])
		im.surface_add_vertex(v[i])
	im.surface_end()

func _ring(v: PackedVector3Array, c: PackedColorArray, p: Vector3, r0: float, r1: float, col: Color) -> void:
	for i in 20:
		var a0 := TAU * i / 20.0
		var a1 := TAU * (i + 1) / 20.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_quad(v, c, p + d0 * r0, p + d0 * r1, p + d1 * r1, p + d1 * r0, col)

func _quad(v: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
	for p in [a, b, d, a, d, e]:
		v.append(p)
		c.append(col)
