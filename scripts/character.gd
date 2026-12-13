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
	"fire": ["shooting/004_Firing_A_Rifle_While_Standing.fbx", true],
	"crouch": ["idle/001_Crouching_Holding_A_Rifle.fbx", true],
	"throw": ["shooting/005_Throwing_Something_Holding_Rifle_Aimed.fbx", false],
	"die1": ["death/001_Dying_Reaction_While_Standing_Holding_A_Rifle.fbx", false],
	"die2": ["death/002_Rifle_Death_From_The_Front.fbx", false],
}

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
		_lib.add_animation(k, a)
		n.free()

## نسخة من الجندي بلون الجيش، وسلاح بإيده اليمنى. يرجّع [المجسم، مشغّل الحركات].
static func make(team: Color, side: int, gun: Mesh, kind := "rifle") -> Array:
	var n: Node3D = _scene.instantiate()
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	ap.add_animation_library("s", _lib)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _tinted(mi.mesh.surface_get_material(s), team, side))
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	# بندقية حقيقية إذا موجودة، وإلا عصا بسيطة
	var g: Node3D = Assets.rifle(side, kind)
	if g != null:
		g.set_meta("grip", true)
	else:
		g = MeshInstance3D.new()
		g.mesh = gun
	g.name = "Gun"
	sk.add_child(g)
	return [n, ap, sk, g, sk.find_bone("mixamorig_RightHand"), sk.find_bone("mixamorig_LeftHand")]

## مسكة البندقية: وضعها بالنسبة لعظمة اليد اليمنى، محسوب من حركة الرمي (اليدين الثنتين على السلاح).
## بكل حركات التصويب المسافة بين اليدين ثابتة، فالبندقية تبقى مثبتة باليد مثل الحقيقي.
const GRIP := Transform3D(Basis(Vector3(0.0673337, 0.261946, -0.962731), Vector3(0.997652, -0.029845, 0.0616557),
	Vector3(-0.0125824, -0.964621, -0.26334)), Vector3(-0.0395713, -0.00431073, -0.00394051))

static func aim_gun(sk: Skeleton3D, g: Node3D, rh: int, lh: int) -> void:
	if rh < 0:
		return
	var hand := sk.get_bone_global_pose(rh)
	if g.has_meta("grip"):
		g.transform = hand * GRIP
		return
	# العصا البسيطة (إذا ماكو بندقية حقيقية): من اليد اليمنى باتجاه اليسرى
	if lh < 0:
		return
	var d := sk.get_bone_global_pose(lh).origin - hand.origin
	if d.length() < 0.01:
		return
	d = d.normalized()
	g.transform = Transform3D(Basis.looking_at(d, Vector3.UP), hand.origin + d * 0.3)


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

static func _tinted(m: Material, team: Color, side: int) -> Material:
	var key := "%d|%d" % [side, m.get_instance_id()]
	if not _mats.has(key):
		var base := m as BaseMaterial3D
		if base == null or base.albedo_texture == null:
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
