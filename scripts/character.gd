extends RefCounted
## الجندي الحقيقي (Swat من Mixamo) مع حركاته.
## ملفات ميكسامو ما تنرفع للمستودع العام: تجي وقت البناء من المكتبة الخاصة لمجلد private/.
## إذا ما موجودة، اللعبة ترجع للمجسمات البسيطة.

const Assets := preload("res://scripts/assets.gd")
const ROOT := "res://private/mixamo/"
const SKIN := ROOT + "character/Swat.fbx"
## اسم الحركة باللعبة: [الملف، تتكرر؟]
const ANIMS := {
	"idle": ["shooting/002_Rifle_Idle.fbx", true],
	"run": ["shooting/003_Running_With_Rifle_Aimed.fbx", true],
	"jog": ["rifle_locomotion/003_Quickly_Walk_Forward_With_Rifle.fbx", true],
	"walk": ["locomotion/004_Walking_While_Aiming_Rifle.fbx", true],
	"cwalk": ["locomotion/005_Crouched_Walking_While_Aiming_Rifle.fbx", true],
	"fire": ["shooting/004_Firing_A_Rifle_While_Standing.fbx", false],
	"reload": ["shooting/008_Reloading_Rifle_While_Standing.fbx", false],
	"hit": ["hit/003_Hit_Reaction_While_Holding_A_Rifle.fbx", false],
	"crouch": ["idle/001_Crouching_Holding_A_Rifle.fbx", true],
	"caim": ["shooting/012_Rifle_Crouched_Idle_Aiming.fbx", true],
	"cfire": ["shooting/011_Rapid_Fire_While_In_Crouch_Posistion.fbx", false],
	"creload": ["shooting/009_Reload_Rifle_While_In_Crouch_Position.fbx", false],
	"chit": ["hit/002_Hit_Reaction_From_Rifle_Crouched.fbx", false],
	"to_prone": ["locomotion/003_Crouching_To_Laying_Prone_Transition.fbx", false],
	"from_prone": ["locomotion/006_Transition_From_Prone_To_Crouch.fbx", false],
	"prone": ["idle/002_Lying_Down_Prone_With_Rifle.fbx", true],
	"pfire": ["shooting/007_Firing_A_Rifle_While_Prone.fbx", false],
	"preload": ["shooting/006_Reloading_Rifle_In_Prone.fbx", false],
	"phit": ["hit/001_Rifle_Prone_Hit_Reaction.fbx", false],
	"throw": ["shooting/005_Throwing_Something_Holding_Rifle_Aimed.fbx", false],
	"die1": ["death/001_Dying_Reaction_While_Standing_Holding_A_Rifle.fbx", false],
	"die2": ["death/002_Rifle_Death_From_The_Front.fbx", false],
	"die_back": ["death/003_Rifle_Death_From_The_Back.fbx", false],
	"cdie": ["death/004_Rifle_Death_Crouched_From_Headshot_Front.fbx", false],
}
## سرعة المشي الحقيقية لكل حركة (متر/ثانية، مقاسة من رجلين الجندي) حتى ما تتزحلق الرجلين
const GAIT := {"run": 4.3, "jog": 2.4, "walk": 1.1, "cwalk": 0.95}
## لحظة ما تطلع القنبلة من الإيد بحركة الرمي (ثانية)
const THROW_RELEASE := 1.85

static func length(n: String) -> float:
	return _lib.get_animation(n).length if _lib != null and _lib.has_animation(n) else 1.0

static var _checked := false
static var _ok := false
static var _scene: PackedScene
static var _lib: AnimationLibrary
static var _mats := {}

static func available() -> bool:
	if not _checked:
		_checked = true
		_ok = ResourceLoader.exists(SKIN)
		for k in ANIMS:
			_ok = _ok and ResourceLoader.exists(ROOT + ANIMS[k][0])
		if _ok:
			_load()
	return _ok

static func _load() -> void:
	_scene = load(SKIN)
	_lib = AnimationLibrary.new()
	for k in ANIMS:
		var n: Node = (load(ROOT + ANIMS[k][0]) as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		var a: Animation = ap.get_animation(ap.get_animation_list()[-1]).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR if ANIMS[k][1] else Animation.LOOP_NONE
		if not k.begins_with("die") and k != "cdie":
			_strip_drift(a)
		_lib.add_animation(k, a)
		n.free()

## بعض حركات ميكسامو تمشّي الجسم لگدام (الورك يتحرك)، فيبتعد عن مكان الجندي الحقيقي.
## نشيل الانزلاق الأفقي للورك ونخلي التمايل الطبيعي.
static func _strip_drift(a: Animation) -> void:
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not str(a.track_get_path(t)).ends_with("Hips"):
			continue
		var n := a.track_get_key_count(t)
		if n < 2:
			return
		var p0: Vector3 = a.track_get_key_value(t, 0)
		var p1: Vector3 = a.track_get_key_value(t, n - 1)
		var t1: float = a.track_get_key_time(t, n - 1)
		for i in n:
			var f: float = a.track_get_key_time(t, i) / maxf(t1, 0.001)
			var v: Vector3 = a.track_get_key_value(t, i)
			var off: Vector3 = p0 + (p1 - p0) * f
			a.track_set_key_value(t, i, Vector3(v.x - off.x + p0.x * 0.0, v.y, v.z - off.z))
		return

## نسخة من الجندي بلون الجيش، وسلاح بإيده اليمنى. يرجّع [المجسم، مشغّل الحركات].
## أجسام الجنود: Swat للقوات العراقية، وLeonard (ملابس عادية بدون درع) لداعش
const BODIES := {"swat": ROOT + "character/Swat.fbx", "insurgent": ROOT + "character/Leonard.fbx", "ins2": ROOT + "character/Insurgent_mesh.res"}
static var _bodies := {}

## بادئة أسماء العظام لهالهيكل (mixamorig_ أو mixamorig9_ ...)
static func prefix(sk: Skeleton3D) -> String:
	var h := sk.get_bone_name(0)
	return h.substr(0, h.find("Hips")) if h.find("Hips") >= 0 else "mixamorig_"

static var _libs := {}

## نسخة من مكتبة الحركات مسارات عظامها بالبادئة المطلوبة
static func lib_for(pre: String) -> AnimationLibrary:
	if pre == "mixamorig_":
		return _lib
	if not _libs.has(pre):
		var L := AnimationLibrary.new()
		for k in _lib.get_animation_list():
			var a: Animation = _lib.get_animation(k).duplicate(true)
			for t in a.get_track_count():
				a.track_set_path(t, NodePath(str(a.track_get_path(t)).replace(":mixamorig_", ":" + pre)))
			L.add_animation(k, a)
		_libs[pre] = L
	return _libs[pre]

## جسم جديد (موديل المستخدم) مربوط بهيكل Leonard: نشيل لبس Leonard ونحط الموديل بداله
static func _swap_body(sk: Skeleton3D) -> void:
	for mi in sk.find_children("*", "MeshInstance3D", false, false):
		mi.free()
	var mi := MeshInstance3D.new(); mi.name = "Insurgent"
	mi.mesh = load(BODIES.ins2); mi.skin = load(BODIES.ins2.replace("_mesh", "_skin"))
	sk.add_child(mi); mi.skeleton = NodePath("..")

## موديل Tripo الجديد: يتفعل لما يصير جاهز (0.18.1 رجع لشكل 0.18.0 بطلب المستخدم)
const USE_INS2 := false
## داعش بجسم Swat (نفس قياسات الجيش) وسكن المستخدم grey
const INS_SWAT := true

## داعش بجسم Swat: الخوذة تنضغط على الراس حتى تصير مثل الشماغ الملفوف، والنظارة تختفي (بدون قطع جديدة)
const WRAP_K := 0.88
const WRAP_ON := false  # تجربة ضغط الخوذة: ما نجحت (الفرق صغير والنظارة ما انمسكت)
static var _wrap_cache := {}
static func _wrap_helmet(m: Mesh, sk: Skeleton3D) -> Mesh:
	if _wrap_cache.has(m): return _wrap_cache[m]
	var hb := sk.find_bone(prefix(sk) + "Head")
	var c := sk.get_bone_global_rest(hb).origin + Vector3(0, 0.09, 0.0)
	var am := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var mat := m.surface_get_material(si) as BaseMaterial3D
		var is_body := mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.get_file().begins_with("Swat_0")
		if is_body:
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			for i in vs.size():
				if vs[i].y < c.y - 0.12 or (vs[i] - c).length() > 0.22:
					continue
				if uv[i].x < 0.1 and uv[i].y < 0.2:
					vs[i] = c  # النظارة
				else:
					vs[i] = c + (vs[i] - c) * WRAP_K
			arr[Mesh.ARRAY_VERTEX] = vs
		var bs := m.surface_get_blend_shape_arrays(si) if m is ArrayMesh else []
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(si) & ~Mesh.ARRAY_FORMAT_VERTEX & ~Mesh.ARRAY_FORMAT_NORMAL & ~Mesh.ARRAY_FORMAT_TEX_UV & ~Mesh.ARRAY_FORMAT_INDEX & ~Mesh.ARRAY_FORMAT_BONES & ~Mesh.ARRAY_FORMAT_WEIGHTS & ~Mesh.ARRAY_FORMAT_TANGENT & ~Mesh.ARRAY_FORMAT_COLOR & ~Mesh.ARRAY_FORMAT_TEX_UV2)
		am.surface_set_material(si, m.surface_get_material(si))
	_wrap_cache[m] = am
	return am

## داعش: قطعة الخوذة والنظارة (سطح Swat_0 من Soldier_head) تنخفي، ويبقى الراس بخامة اللثام
static var _hid: Material
static func _hidden() -> Material:
	if _hid == null:
		var sm := ShaderMaterial.new(); sm.shader = Shader.new()
		sm.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment(){ discard; }"
		_hid = sm
	return _hid
static func _is_atlas(m: Material) -> bool:
	var b := m as BaseMaterial3D
	return b != null and b.albedo_texture != null and b.albedo_texture.resource_path.get_file().begins_with("Swat_0")

## نفخ قماش اللثام شوية عن الوجه (الأماكن الغامقة بصورة الوجه، مو العيون)
const PUFF := 0.008
static var _puffed := {}
static func _puff_head(m: Mesh) -> Mesh:
	if _puffed.has(m): return _puffed[m]
	var fp := SKINS + str(skin_names[1]) + "_face.png"
	if not ResourceLoader.exists(fp): return m
	var img: Image = (load(fp) as Texture2D).get_image()
	if img.is_compressed(): img.decompress()
	var am := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var mat := m.surface_get_material(si) as BaseMaterial3D
		if mat != null and mat.albedo_texture != null and mat.albedo_texture.resource_path.get_file().begins_with("Swat_1"):
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			# نفس المكان (حواف UV) لازم ينزاح سوا، وإلا تنفتح شقوق
			var grp := {}
			for i in vs.size():
				var k := Vector3i((vs[i] * 2000.0).round())
				if not grp.has(k): grp[k] = [Vector3.ZERO, false, []]
				var u := uv[i]
				var px := img.get_pixel(clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
				grp[k][0] += ns[i]
				if px.get_luminance() < 0.2: grp[k][1] = true
				grp[k][2].append(i)
			for k in grp:
				if not grp[k][1]: continue
				var nn: Vector3 = (grp[k][0] as Vector3).normalized()
				for i in grp[k][2]:
					vs[i] += nn * PUFF
			arr[Mesh.ARRAY_VERTEX] = vs
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(si) & ~(Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV2))
		am.surface_set_material(si, m.surface_get_material(si))
	_puffed[m] = am
	return am

## لفّة عمامة: حلقتين Torus (24×10) مايلات فوق الجبهة ومؤخرة الراس، بنفس قماش اللثام
static var _turban_mesh: Mesh
static func _turban(sk: Skeleton3D, head: MeshInstance3D) -> void:
	var hb := sk.find_bone(prefix(sk) + "Head")
	if hb < 0: return
	if _turban_mesh == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		var rings := [[Vector3(0, 1.672, -0.026), 0.087, 0.019, deg_to_rad(6), deg_to_rad(-16)], [Vector3(0, 1.69, -0.03), 0.081, 0.017, deg_to_rad(-7), deg_to_rad(-24)]]
		var ph := [rng.randf() * TAU, rng.randf() * TAU]
		for r in rings.size():
			var R: float = rings[r][1]; var rr: float = rings[r][2]
			var b := Basis(Vector3.FORWARD, rings[r][3]) * Basis(Vector3.RIGHT, rings[r][4])
			var M := 24; var N := 10
			var pts := []
			for i in M + 1:
				var a := TAU * i / M
				var row := []
				for j in N + 1:
					var t := TAU * j / N
					var fold := 1.0 + 0.18 * sin(a * 3.0 + ph[r]) * cos(t * 2.0) + 0.08 * sin(a * 7.0 + t)
					var rad := rr * fold
					var p := Vector3((R + rad * cos(t)) * cos(a), rad * sin(t), (R + rad * cos(t)) * sin(a))
					var nrm := Vector3(cos(t) * cos(a), sin(t), cos(t) * sin(a))
					row.append([rings[r][0] + b * p, b * nrm, Vector2(0.25 + 0.5 * i / M, 0.45 + 0.08 * j / N)])
				pts.append(row)
			for i in M:
				for j in N:
					for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
						var v = pts[q[0]][q[1]]
						st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])
		_turban_mesh = st.commit()
	var att := BoneAttachment3D.new(); att.bone_name = prefix(sk) + "Head"; sk.add_child(att)
	var mi := MeshInstance3D.new(); mi.mesh = _turban_mesh
	mi.transform = sk.get_bone_global_rest(hb).affine_inverse()
	var fp := SKINS + str(skin_names[1]) + "_face.png"
	var mat := StandardMaterial3D.new(); mat.roughness = 0.95
	if ResourceLoader.exists(fp): mat.albedo_texture = load(fp)
	else: mat.albedo_color = Color(0.08, 0.08, 0.08)
	mi.material_override = mat
	att.add_child(mi)

## لبس أفغاني على جسم Swat: نشيل واقيات الركب وحافظة الفخذ، نوسّع البنطرون والقميص، ونلصق لوح الظهر
const LOOSE := 0.012
static var _afg := {}
static func _afghan(m: Mesh) -> Mesh:
	if _afg.has(m): return _afg[m]
	var am := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		# قطع منفصلة (حسب المثلثات والمكان)
		var par := PackedInt32Array(); par.resize(vs.size())
		for i in vs.size(): par[i] = i
		var root := func(x: int) -> int:
			while par[x] != x:
				par[x] = par[par[x]]; x = par[x]
			return x
		for t in range(0, idx.size(), 3):
			for k in [1, 2]:
				var ra: int = root.call(idx[t]); var rb: int = root.call(idx[t + k])
				if ra != rb: par[ra] = rb
		var seen := {}
		for i in vs.size():
			var kk := Vector3i((vs[i] * 5000.0).round())
			if seen.has(kk):
				var ra: int = root.call(i); var rb: int = root.call(seen[kk])
				if ra != rb: par[ra] = rb
			else: seen[kk] = i
		var cnt := {}; var lo := {}; var hi := {}
		for i in vs.size():
			var r: int = root.call(i)
			cnt[r] = cnt.get(r, 0) + 1
			lo[r] = (lo.get(r, Vector3(9, 9, 9)) as Vector3).min(vs[i]); hi[r] = (hi.get(r, -Vector3(9, 9, 9)) as Vector3).max(vs[i])
		var big := -1
		for r in cnt:
			if big < 0 or cnt[r] > cnt[big]: big = r
		# مكان واقي الركبة بالأطلس
		var knee := Rect2(0.6, 0.84, 0.2, 0.15)
		# محور الرجل ونصف قطر البنطرون عند الركبة (بدون الواقي)
		var kc := [Vector2.ZERO, Vector2.ZERO]; var kn := [0, 0]
		for i in vs.size():
			if root.call(i) == big and vs[i].y > 0.36 and vs[i].y < 0.62:
				var sd := 0 if vs[i].x < 0 else 1
				kc[sd] += Vector2(vs[i].x, vs[i].z); kn[sd] += 1
		for sd in 2:
			if kn[sd] > 0: kc[sd] /= kn[sd]
		var kd := [[], []]
		for i in vs.size():
			if root.call(i) == big and vs[i].y > 0.36 and vs[i].y < 0.62:
				var sd := 0 if vs[i].x < 0 else 1
				kd[sd].append((Vector2(vs[i].x, vs[i].z) - (kc[sd] as Vector2)).length())
		var kr := [0.0, 0.0]
		for sd in 2:
			kd[sd].sort()
			if kd[sd].size() > 0: kr[sd] = kd[sd][int(kd[sd].size() * 0.55)]
		# نفس المكان ينزاح سوا (حواف UV)
		var avg := {}
		for i in vs.size():
			var kk := Vector3i((vs[i] * 2000.0).round())
			avg[kk] = (avg.get(kk, Vector3.ZERO) as Vector3) + ns[i]
		for i in vs.size():
			var r: int = root.call(i)
			var v := vs[i]
			var lo_r: Vector3 = lo[r]; var hi_r: Vector3 = hi[r]
			# حافظة المسدس وأحزمة الفخذ (قطع صغيرة على الفخذ)
			if r != big and lo_r.y > 0.5 and hi_r.y < 0.96 and absf(lo_r.x + hi_r.x) * 0.5 > 0.11:
				vs[i] = Vector3(signf(v.x) * 0.1, 0.8, 0.0)
				continue
			var nn: Vector3 = (avg[Vector3i((v * 2000.0).round())] as Vector3).normalized()
			# بنطرون فضفاض + طرف القميص
			if r == big and v.y > 0.14 and v.y < 1.02:
				var w := clampf((v.y - 0.14) / 0.1, 0.0, 1.0)
				vs[i] = v + Vector3(nn.x, 0, nn.z).normalized() * LOOSE * w
			if r == big and v.y > 0.34 and v.y < 0.64:
				var sd := 0 if v.x < 0 else 1
				var d: Vector2 = Vector2(vs[i].x, vs[i].z) - (kc[sd] as Vector2)
				var lim := float(kr[sd]) + 0.004 + LOOSE
				if d.length() > lim:
					d = d.normalized() * lim
					vs[i] = Vector3((kc[sd] as Vector2).x + d.x, vs[i].y, (kc[sd] as Vector2).y + d.y)
			# لوح الظهر يلتصق بالقميص
			if v.y > 0.98 and v.y < 1.48 and v.z < -0.105:
				vs[i].z = -0.105 + (v.z + 0.105) * 0.3
		arr[Mesh.ARRAY_VERTEX] = vs
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m.surface_get_format(si) & ~(Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV2))
		am.surface_set_material(si, m.surface_get_material(si))
	_afg[m] = am
	return am

static func body_for(side: int) -> String:
	if side == 1 and USE_INS2 and ResourceLoader.exists(BODIES.ins2): return "ins2"
	if side == 1 and INS_SWAT: return "swat"
	return "insurgent" if side == 1 and ResourceLoader.exists(BODIES.insurgent) else "swat"

static func make(team: Color, side: int, gun: Mesh, kind := "rifle", skin := "") -> Array:
	var sk_name: String = skin if skin != "" else str(skin_names[side])
	var body := body_for(side)
	if not _bodies.has(body):
		_bodies[body] = _scene if body == "swat" else load(BODIES["insurgent" if body == "ins2" else body])
	var n: Node3D = (_bodies[body] as PackedScene).instantiate()
	# ميكسامو يسمّي عظام كل شخصية ببادئة مختلفة (mixamorig9_)، فنعطيها نسخة من الحركات بنفس البادئة
	var sk0: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	if body == "ins2":
		_swap_body(sk0)
	var pre := prefix(sk0)
	if body == "insurgent":
		_dress_insurgent(n, sk0)
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	ap.add_animation_library("s", lib_for(pre))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if body != "swat":
			break
		if side == 1 and INS_SWAT and WRAP_ON:
			mi.mesh = _wrap_helmet(mi.mesh, n.find_children("*", "Skeleton3D", true, false)[0])
		if side == 1 and INS_SWAT and "body" in mi.name.to_lower():
			mi.mesh = _afghan(mi.mesh)
		if side == 1 and INS_SWAT and "head" in mi.name.to_lower():
			mi.mesh = _puff_head(mi.mesh)
			_turban(n.find_children("*", "Skeleton3D", true, false)[0], mi)
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _tinted(mi.mesh.surface_get_material(s), team, side, sk_name))
			if side == 1 and INS_SWAT and "head" in mi.name.to_lower() and _is_atlas(mi.mesh.surface_get_material(s)):
				mi.set_surface_override_material(s, _hidden())
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	# الرشاش: RPK (نفس جسم الـAK بسبطانة أطول ودرم وحامل مطوي). البقية: M4 للعراقيين وAK لداعش
	# سلاح كل جندي حسب قوته ودوره (Char.RIFLE_OF / MG_OF / SNIPER_OF)
	var wid: String = str(RIFLE_OF.get(sk_name, "m4")) if side == 0 else ("m16" if randf() < 0.2 else "ak47")
	if side == 0 and RIFLE_MIX.has(sk_name) and randf() < (mix_rate if mix_rate >= 0.0 else float(RIFLE_MIX[sk_name][1])):
		wid = str(RIFLE_MIX[sk_name][0])
	if kind == "mg":
		wid = str(MG_OF.get(sk_name, "rpk"))
	elif kind == "sniper":
		wid = str(SNIPER_OF.get(sk_name, "svd"))
	elif kind == "assault" and side == 0 and SHOTGUN_OF.has(sk_name) and randf() < shotgun_rate:
		wid = "benelli"
	if not weapon_ok(wid):
		wid = "m4" if side == 0 else "ak47"
	if weapon_ok(wid):
		# الطريقة الجديدة: سلاح بحجمه الحقيقي ونقاطه، مثبّت بالإيد اليمنى، واليسرى بالـIK
		var w: Dictionary = _wdefs[wid]
		var g := _weapon_node(wid)
		if stick_only:
			w = {"fore": Vector3(0, 0.04, -0.30), "muzzle": Vector3(0, 0, -0.54), "lift": Vector3.ZERO}
		_apply_look(g, sk_name)
		sk.add_child(g)
		GunRig.calibrate(sk, lib_for(pre).get_animation("fire"))
		var rig = GunRig.new()
		rig.name = "GunRig"
		sk.add_child(rig)
		rig.setup(sk, g, w.fore)
		rig.body = n
		# فرقة الآر بي جي: بندقية بالإيد، والآر بي جي وصاروخه على الظهر لحد ما تبين آلية
		var extra = null
		var lid: String = str(AT_OF.get(sk_name, "rpg7"))
		if not weapon_ok(lid):
			lid = "rpg7"
		if kind == "rpg" and weapon_ok(lid):
			var rw: Dictionary = _wdefs[lid]
			var rn := _weapon_node(lid)
			var head: Node3D = null
			if lid == "rpg7" and ResourceLoader.exists(WPN + "rpg7_rocket.glb"):
				head = (load(WPN + "rpg7_rocket.glb") as PackedScene).instantiate()
				head.transform = rw.align
				rn.add_child(head)
			_apply_look(rn, sk_name)
			sk.add_child(rn)
			rig.back = rn
			rig.back_off = BACK_RPG
			extra = {"node": rn, "fore": rw.fore, "muzzle": rw.muzzle, "lift": rw.lift, "head": head,
				"rifle": g, "rifle_fore": w.fore, "rifle_muzzle": w.muzzle}
		return [n, ap, sk, g, sk.find_bone(pre + "RightHand"), sk.find_bone(pre + "LeftHand"), w.muzzle, rig, extra]
	# بندقية حقيقية إذا موجودة، وإلا عصا بسيطة
	var g: Node3D = Assets.rifle(side, kind)
	if g != null:
		g.set_meta("grip", true)
	else:
		g = MeshInstance3D.new()
		g.mesh = gun
	g.name = "Gun"
	if kind == "rpg":
		g.set_meta("shoulder", true)
	sk.add_child(g)
	return [n, ap, sk, g, sk.find_bone(pre + "RightHand"), sk.find_bone(pre + "LeftHand"), _tip(g), null, null]

## الأسلحة الحقيقية (من المكتبة): ملف GLB بحجمه الحقيقي + نقاط المقبض والواقية والفوهة (points.json).
## نحسب لكل سلاح تحويل يخلي المقبض بالأصل والسبطانة على -Z (نفس العصا المعيارية).
const GunRig := preload("res://scripts/gunrig.gd")
const WPN := "res://private/packs/wpn/"
static var _wdefs := {}
static var stick_only := false
## مكان السلاح على الظهر (بإحداثيات عظمة Spine2): مايل من الكتف للخصر
static var BACK_RPG := Transform3D(Basis(Vector3.FORWARD, deg_to_rad(35.0)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.05, -0.05, -0.2))
static var BACK_RIFLE := Transform3D(Basis(Vector3.FORWARD, deg_to_rad(-35.0)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.05, -0.15, -0.17))

## بندقية كل قوة عراقية (داعش: AK). الرشاش RPK للكل، والآر بي جي للكل
const RIFLE_OF := {"golden": "m4", "swat": "m4", "erd": "vhs2", "commando": "m4", "army": "m16",
	"police": "ak47", "pmf": "ak47", "border": "ak47", "peshmerga": "g36"}
## بندقية ثانية لقسم من جنود القوة: [السلاح، النسبة]
const RIFLE_MIX := {"swat": ["mp5", 0.4], "police": ["vhs2", 0.3], "erd": ["m4", 0.3], "peshmerga": ["aks", 0.3]}
static var mix_rate := -1.0
## الرشاش والقناصة والقاذف لكل قوة (داعش: rpk / svd / rpg7). PKM لسه ما عنده موديل
const MG_OF := {"golden": "m249", "swat": "m249"}
const SNIPER_OF := {"golden": "m24", "swat": "m24"}
const AT_OF := {"golden": "at4", "swat": "at4"}
## قوات تستخدم الشوزن Benelli M4 (نص جنود فرقة الاقتحام)
static var shotgun_rate := 0.5
const SHOTGUN_OF := {"golden": 1, "swat": 1, "erd": 1, "police": 1}
## شكل السلاح لكل قوة: looks/<خامة>_<سكن>.jpg (ak يغطي ak47 و aks، rpk، m4، rpg). إذا ماكو ملف يبقى الأصلي
static var _look_mats := {}

static func _apply_look(node: Node, sk_name: String) -> void:
	if stick_only or sk_name == "":
		return
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nm := mat.resource_name.to_lower()
			var t := ""
			for k in ["rpk", "ak", "m249", "m24", "m16", "m4", "svd", "at4", "rpg"]:
				if nm.begins_with(k):
					t = k
					break
			if t == "":
				continue
			var key := "%s_%s" % [t, sk_name]
			if not _look_mats.has(key):
				var path := WPN + "looks/" + key + ".jpg"
				_look_mats[key] = null
				if ResourceLoader.exists(path):
					var d := mat.duplicate() as StandardMaterial3D
					d.albedo_texture = load(path)
					_look_mats[key] = d
			if _look_mats[key] != null:
				m.set_surface_override_material(s, _look_mats[key])

static func _weapon_node(id: String) -> Node3D:
	var g := Node3D.new()
	g.name = "Gun_" + id
	if stick_only:
		g.add_child(_stick())
		return g
	var model: Node3D = (load(WPN + id + ".glb") as PackedScene).instantiate()
	model.transform = _wdefs[id].align
	g.add_child(model)
	return g

static func _stick() -> Node3D:
	var h := Node3D.new()
	for part in [[Vector3(0.025, 0.025, 0.84), Vector3(0, 0, -0.12), Color(0.15, 0.15, 0.15)],
			[Vector3(0.05, 0.05, 0.05), Vector3.ZERO, Color(1, 0, 0)],
			[Vector3(0.05, 0.05, 0.05), Vector3(0, 0.04, -0.30), Color(0, 1, 0)],
			[Vector3(0.05, 0.05, 0.05), Vector3(0, 0, -0.54), Color(0, 0.3, 1)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.position = part[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = part[2]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		h.add_child(mi)
	return h

static func weapon_ok(id: String) -> bool:
	if _wdefs.has(id):
		return _wdefs[id] != null
	_wdefs[id] = null
	if not ResourceLoader.exists(WPN + id + ".glb") or not FileAccess.file_exists(WPN + "points.json"):
		return false
	var all = JSON.parse_string(FileAccess.get_file_as_string(WPN + "points.json"))
	if all == null or not all.has(id):
		return false
	var d: Dictionary = all[id]
	var gp := Vector3(d.grip[0], d.grip[1], d.grip[2])
	var fp := Vector3(d.fore[0], d.fore[1], d.fore[2])
	var mp := Vector3(d.muzzle[0], d.muzzle[1], d.muzzle[2])
	# اتجاه السبطانة = محور الموديل نفسه (مو خط المقبض للفوهة، لأن الفوهة أعلى من المقبض)
	var f := Vector3(0, 0, signf(mp.z - gp.z))
	var mb := Basis.looking_at(f, Vector3.UP)
	var to_canon := Transform3D(mb, gp).affine_inverse()
	var lf: Array = d.get("lift", [0, 0, 0])
	_wdefs[id] = {"align": to_canon, "fore": to_canon * fp, "muzzle": to_canon * mp, "lift": Vector3(lf[0], lf[1], lf[2])}
	return true

## فوهة السلاح بإحداثيات السلاح: أبعد نقطة لگدام (-Z) من كل مجسماته.
static func _tip(g: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for mi in g.find_children("*", "MeshInstance3D", true, false) + ([g] if g is MeshInstance3D else []):
		var t: Transform3D = Transform3D() if mi == g else _rel(g, mi)
		var b: AABB = t * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return Vector3(0, 0, -0.4)
	var c := box.get_center()
	return Vector3(c.x, c.y, box.position.z)

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var cur: Node = n
	while cur != root and cur is Node3D:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

## السلاح يمتد من اليد اليمنى باتجاه اليسرى، فيطلع صحيح بكل الحركات (وقوف، رمي، جلوس).
## free_hand: 1 = السلاح يتبع الإيد اليمنى بنفس مسكتها الأخيرة (تعبئة، انبطاح)، 2 = اليسرى (لما يرمي قنبلة باليمنى)
static func aim_gun(sk: Skeleton3D, g: Node3D, rh: int, lh: int, kick := 0.0, free_hand := 0) -> void:
	if rh < 0 or lh < 0:
		return
	var hand: Transform3D = sk.get_bone_global_pose(rh)
	var lhand: Transform3D = sk.get_bone_global_pose(lh)
	if free_hand == 1 and g.has_meta("rel"):
		g.transform = hand * (g.get_meta("rel") as Transform3D)
		return
	if free_hand == 2 and g.has_meta("rel_l"):
		g.transform = lhand * (g.get_meta("rel_l") as Transform3D)
		return
	var a := sk.get_bone_global_pose(rh).origin
	var b := sk.get_bone_global_pose(lh).origin
	var d := b - a
	if d.length() < 0.01:
		return
	d = d.normalized()
	# البندقية الحقيقية أصلها المقبض فتنحط باليد، والعصا من نصها
	var at: Vector3 = a + Vector3(0, -0.04, 0) if g.has_meta("grip") else a + d * 0.3
	# الآر بي جي ينحط على الكتف: أعلى وراجع لورا شوية
	if g.has_meta("shoulder"):
		at += Vector3(0, 0.2, 0) - d * 0.22
	var bs := Basis.looking_at(d, Vector3.UP)
	# الارتداد: السلاح يرجع لورا ويرتفع شوية لحظة الإطلاق
	if kick > 0.0:
		bs = bs.rotated(bs.x, kick * 0.12)
		at -= d * kick * 0.06
	g.transform = Transform3D(bs, at)
	if kick <= 0.0:
		g.set_meta("rel", hand.affine_inverse() * g.transform)
		g.set_meta("rel_l", lhand.affine_inverse() * g.transform)


## لون اللبس: نشيل ألوان Swat الزرگة ونخلي اللبس رمادي، وبعدين نصبغه:
## الفرقة الذهبية أسود، والعدو خاكي. يشتغل على كل التلفونات لأنه بالرسم مو بتعديل الصورة.
const UNIFORM := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float bright = 1.0;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = vec3(l) * bright * tint;
	ROUGHNESS = 0.85;
}
"""
static var _shader: Shader

## سكن لكل جيش (مسوّى من أطلس Swat: القماش انصبغ بنقشة، والظلال باقية). إذا موجود يتبدل بدال الصبغ.
const SKINS := "res://private/mixamo/character/skins/"
static var skin_names := ["golden", "isis2"]

static func _tinted(m: Material, team: Color, side: int, sk_name := "") -> Material:
	if sk_name == "": sk_name = str(skin_names[side])
	var key := "%d|%d|%s" % [side, m.get_instance_id(), sk_name]
	if not _mats.has(key):
		var base := m as BaseMaterial3D
		if base == null or base.albedo_texture == null:
			_mats[key] = m
			return m
		var sp := SKINS + sk_name + ".png"
		if base.albedo_texture.resource_path.get_file().begins_with("Swat_0") and ResourceLoader.exists(sp):
			var nm := base.duplicate() as BaseMaterial3D
			nm.albedo_texture = load(sp)
			nm.roughness = 0.85
			_mats[key] = nm
			return nm
		# وجه مرسوم (لثام مثلاً): <اسم>_face.png بنفس ترتيب Swat_1
		var fp := SKINS + sk_name + "_face.png"
		if base.albedo_texture.resource_path.get_file().begins_with("Swat_1") and ResourceLoader.exists(fp):
			var fm := base.duplicate() as BaseMaterial3D
			fm.albedo_texture = load(fp)
			_mats[key] = fm
			return fm
		if ResourceLoader.exists(sp):
			# الوجه وباقي القطع: بلونها الأصلي، بدون صبغ
			_mats[key] = m
			return m
		if _shader == null:
			_shader = Shader.new()
			_shader.code = UNIFORM
		var sm := ShaderMaterial.new()
		sm.shader = _shader
		sm.set_shader_parameter("tex", base.albedo_texture)
		sm.set_shader_parameter("tint", Vector3(1.0, 1.0, 1.0) if side == 0 else Vector3(0.95, 0.8, 0.58))
		sm.set_shader_parameter("bright", 0.42 if side == 0 else 1.05)
		_mats[key] = sm
	return _mats[key]

## فلاش الفوهة: ثلاث صفايح متقاطعة (جانبين ووجه) بلون لهب، تنضاف للضوء (additive).
static var _flash: Mesh

static func flash_mesh() -> Mesh:
	if _flash != null:
		return _flash
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 1.0, 0.85, 1.0))
	gr.set_color(1, Color(1.0, 0.45, 0.05, 0.0))
	gr.add_point(0.4, Color(1.0, 0.72, 0.2, 0.95))
	gt.gradient = gr
	gt.width = 64
	gt.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = gt
	m.no_depth_test = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# جانبين على طول السبطانة (لگدام = -Z)، ووجه نجمي على الفوهة
	var L := 0.5
	var W := 0.13
	for q in [[Vector3(0, -W, 0.04), Vector3(0, W, 0.04), Vector3(0, W, -L), Vector3(0, -W, -L)],
			[Vector3(-W, 0, 0.04), Vector3(W, 0, 0.04), Vector3(W, 0, -L), Vector3(-W, 0, -L)],
			[Vector3(-0.2, -0.2, -0.02), Vector3(0.2, -0.2, -0.02), Vector3(0.2, 0.2, -0.02), Vector3(-0.2, 0.2, -0.02)]]:
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[i])
			st.add_vertex(q[i])
	st.set_material(m)
	_flash = st.commit()
	return _flash


## داعش: قميص غامق، بنطرون زيتوني، بسطال غامق، لثام وشماغ على الراس، وجعبة قماش على الصدر
const INS_TINT := {"Sweater": [Vector3(0.22, 0.22, 0.21), 0.9], "Collar": [Vector3(0.2, 0.2, 0.19), 0.9],
	"Pants": [Vector3(0.42, 0.44, 0.33), 2.4], "Shoes": [Vector3(0.25, 0.22, 0.18), 0.8]}
static var _ins_mats := {}
## سكن داعش مرسوم (نفس ترتيب Leonard_0): إذا موجود يتبدل بدال الصبغ
const INS_SKIN := "res://private/mixamo/character/skins/isis.png"
static var ins_skin := INS_SKIN

static func _dress_insurgent(n: Node3D, sk: Skeleton3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var key := ""
		for k in INS_TINT:
			if k in mi.name:
				key = k
		if "Hair" in mi.name or "Eyelashes" in mi.name:
			mi.visible = false
			continue
		if ResourceLoader.exists(ins_skin):
			if not _ins_mats.has("skin"):
				var b0 := (mi.mesh.surface_get_material(0) as BaseMaterial3D).duplicate() as BaseMaterial3D
				b0.albedo_texture = load(ins_skin)
				_ins_mats["skin"] = b0
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, _ins_mats["skin"])
			continue
		if key == "":
			continue
		if not _ins_mats.has(key):
			var base := mi.mesh.surface_get_material(0) as BaseMaterial3D
			if _shader == null:
				_shader = Shader.new()
				_shader.code = UNIFORM
			var sm := ShaderMaterial.new()
			sm.shader = _shader
			if base != null and base.albedo_texture != null:
				sm.set_shader_parameter("tex", base.albedo_texture)
			sm.set_shader_parameter("tint", INS_TINT[key][0] * 2.2)
			sm.set_shader_parameter("bright", INS_TINT[key][1])
			_ins_mats[key] = sm
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _ins_mats[key])
	_gear(sk)

## العدة (مصممة بـBlender على جسم Leonard بوضعية الراحة): لثام وشماغ، جعبة صدر، وحزام.
## كل قطعة تنربط بعظمتها، وتتحرك وياها.
const GEAR := {"wrap": "Head", "rig": "Spine2", "belt": "Hips"}
static var _gear_scenes := {}

static func _gear(sk: Skeleton3D) -> void:
	var pre := prefix(sk)
	for id in GEAR:
		var path: String = ROOT + "character/gear/" + id + ".glb"
		if not ResourceLoader.exists(path):
			continue
		if not _gear_scenes.has(id):
			_gear_scenes[id] = load(path)
		var bi := sk.find_bone(pre + GEAR[id])
		if bi < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = pre + GEAR[id]
		sk.add_child(att)
		var g: Node3D = (_gear_scenes[id] as PackedScene).instantiate()
		# القطعة مصممة بإحداثيات الجسم، فنرجعها لإحداثيات العظمة بوضعية الراحة
		g.transform = sk.get_bone_global_rest(bi).affine_inverse()
		att.add_child(g)

