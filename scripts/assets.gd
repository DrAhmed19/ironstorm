extends RefCounted
## أصول مجانية (CC0) من المكتبة الخاصة: دبابة، جيب، بنادق، أصوات، أرض، وسماء.
## تجي وقت البناء لمجلد private/packs. أي شي ناقص، اللعبة تكمل بالمجسمات البسيطة.

const Kit := preload("res://scripts/meshkit.gd")
const P := "res://private/packs/"
const TANK := P + "tank/Tank2.fbx"
const JEEP := P + "jeep/gaz67.fbx"
## الفرقة الذهبية بـM4، والعدو بكلاشنكوف
const RIFLES := [P + "guns/AssaultRifle2_1.fbx", P + "guns/AssaultRifle_1.fbx"]
const MG := P + "weapons/MachineGun.fbx"
const RPG := P + "weapons/RocketLauncher.gltf"
const GROUND := P + "tex/Ground054_1K-JPG_Color.jpg"
const GROUND_N := P + "tex/Ground054_1K-JPG_NormalGL.jpg"
const SKY := P + "sky/qwantani_noon_puresky_1k.hdr"
const SOUNDS := {
	"shot": [P + "snd/shot_01.ogg", P + "snd/shot_02.ogg", P + "snd/shot_03.ogg"],
	"cannon": [P + "snd/cannon_01.ogg", P + "snd/cannon_02.ogg"],
	"boom": [P + "snd/bang_01.ogg", P + "snd/bang_02.ogg", P + "snd/bang_03.ogg"],
}
## أصوات الجندي (مقطّعة ومعدّلة من حزم CC0): كل نوع ملفات snd2/<نوع>_<رقم>.ogg
const SOLDIER_SND := {"rifle": 6, "mg": 3, "rpg": 1, "reload": 2, "step": 6, "pain": 8, "yell": 8}
## إذا صوت الجندي ناقص، نستعمل البديل القديم
const SND_FALLBACK := {"rifle": "shot", "mg": "shot", "rpg": "cannon"}

static var _cache := {}

static func has(path: String) -> bool:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path] != null

static func res(path: String):
	return _cache[path] if has(path) else null

## مجسم من FBX: يصلّح الشفافية (موديلات Quaternius شفافة بالغلط)، يصبغ للجيش الثاني، ويرجّع نسخة.
static func model(path: String, side: int) -> Node3D:
	var n: Node3D = (res(path) as PackedScene).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _fixed(mi.mesh.surface_get_material(s), side))
	return n

static func _fixed(m: Material, side: int) -> Material:
	var key := "mat|%d|%d" % [side, m.get_instance_id() if m else 0]
	if not _cache.has(key):
		var d: StandardMaterial3D = m.duplicate() if m is StandardMaterial3D else StandardMaterial3D.new()
		d.albedo_color.a = 1.0
		d.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		if side == 1:
			d.albedo_color = d.albedo_color * Color(0.85, 0.62, 0.52)
		_cache[key] = d
	return _cache[key]

## سلاح للجنود أو الآليات: عقدة فوهتها باتجاه -Z بالطول المطلوب.
## muzzle_x: الفوهة على +X بالموديل (Quaternius)، وإلا على -Z. paint: لون يغطي ألوان الموديل (للآر بي جي الكرتوني).
static func weapon(path: String, side: int, length: float, muzzle_x: bool, paint := Color(0, 0, 0, 0)) -> Node3D:
	if not has(path):
		return null
	var src := model(path, side)
	var holder := Node3D.new()
	var mis := src.find_children("*", "MeshInstance3D", true, false)
	var ab := AABB()
	for i in mis.size():
		var b: AABB = _rel(mis[i], src) * mis[i].get_aabb()
		ab = b if i == 0 else ab.merge(b)
	var k := length / maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	var rot := Basis(Vector3.UP, PI * 0.5) if muzzle_x else Basis()
	for mi in mis:
		var g := MeshInstance3D.new()
		g.mesh = mi.mesh
		for s in mi.mesh.get_surface_count():
			g.set_surface_override_material(s, mi.get_surface_override_material(s))
		if paint.a > 0.0:
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(paint.r, paint.g, paint.b)
			pm.roughness = 0.8
			g.material_override = pm
		g.transform = Transform3D(rot.scaled(Vector3.ONE * k), Vector3.ZERO) * _rel(mi, src)
		holder.add_child(g)
	src.free()
	return holder

static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

## بندقية الجندي حسب الفرقة: M4/كلاشنكوف، رشاش للرشاشات، وقاذف للآر بي جي.
static func rifle(side: int, kind := "rifle") -> Node3D:
	match kind:
		"mg":
			return weapon(MG, side, 1.2, false)
		"rpg":
			# القاذف الكرتوني بالمكتبة ما يشبه الحقيقي، فنرسم آر بي جي-7
			var h := Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = Kit.rpg7()
			h.add_child(mi)
			return h
	return weapon(RIFLES[side], side, 0.9, true)

static func ground_material() -> StandardMaterial3D:
	if not has(GROUND):
		return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = res(GROUND)
	if has(GROUND_N):
		m.normal_enabled = true
		m.normal_texture = res(GROUND_N)
	m.uv1_scale = Vector3(26, 26, 26)
	m.roughness = 1.0
	return m

static func sky_material() -> Material:
	if not has(SKY):
		return null
	var m := PanoramaSkyMaterial.new()
	m.panorama = res(SKY)
	return m

static func sound(kind: String) -> AudioStream:
	if SOLDIER_SND.has(kind):
		var f := P + "snd2/%s_%d.ogg" % [kind, randi_range(1, SOLDIER_SND[kind])]
		if has(f):
			return res(f)
		kind = SND_FALLBACK.get(kind, "")
	var list: Array = SOUNDS.get(kind, [])
	if list.is_empty():
		return null
	var p: String = list.pick_random()
	return res(p) if has(p) else null
