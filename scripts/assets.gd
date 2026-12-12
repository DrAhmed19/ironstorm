extends RefCounted
## أصول مجانية (CC0) من المكتبة الخاصة: دبابة، جيب، بنادق، أصوات، أرض، وسماء.
## تجي وقت البناء لمجلد private/packs. أي شي ناقص، اللعبة تكمل بالمجسمات البسيطة.

const P := "res://private/packs/"
const TANK := P + "tank/Tank2.fbx"
const JEEP := P + "jeep/gaz67.fbx"
## الفرقة الذهبية بـM4، والعدو بكلاشنكوف
const RIFLES := [P + "guns/AssaultRifle2_1.fbx", P + "guns/AssaultRifle_1.fbx"]
const GROUND := P + "tex/Ground054_1K-JPG_Color.jpg"
const GROUND_N := P + "tex/Ground054_1K-JPG_NormalGL.jpg"
const SKY := P + "sky/qwantani_noon_puresky.hdr"
const SOUNDS := {
	"shot": [P + "snd/shot_01.ogg", P + "snd/shot_02.ogg", P + "snd/shot_03.ogg"],
	"cannon": [P + "snd/cannon_01.ogg", P + "snd/cannon_02.ogg"],
	"boom": [P + "snd/bang_01.ogg", P + "snd/bang_02.ogg", P + "snd/bang_03.ogg"],
}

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

## البندقية: عقدة مقبضها بالأصل وفوهتها باتجاه -Z، بطول 0.9 متر.
static func rifle(side: int) -> Node3D:
	var path: String = RIFLES[side]
	if not has(path):
		return null
	var src := model(path, side)
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var xf: Transform3D = mi.transform
	var ab: AABB = xf * mi.get_aabb()
	var k := 0.9 / maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	var holder := Node3D.new()
	var g := MeshInstance3D.new()
	g.mesh = mi.mesh
	for s in mi.mesh.get_surface_count():
		g.set_surface_override_material(s, mi.get_surface_override_material(s))
	# الفوهة على +X بالموديل، ندوّرها لـ-Z
	g.transform = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * k), Vector3.ZERO) * xf
	holder.add_child(g)
	src.free()
	return holder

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
	var list: Array = SOUNDS.get(kind, [])
	if list.is_empty():
		return null
	var p: String = list.pick_random()
	return res(p) if has(p) else null
