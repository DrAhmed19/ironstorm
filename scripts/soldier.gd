extends Node3D
## جندي: يمشي بالمسار، يلتجئ للغطاء، ويرمي على أقرب عدو يشوفه.

const D := preload("res://scripts/defs.gd")
const Kit := preload("res://scripts/meshkit.gd")
const Char := preload("res://scripts/character.gd")
const Assets := preload("res://scripts/assets.gd")

var game
var sq
var side := 0
var hp := 100.0
var dead := false
var path := PackedVector3Array()
var path_i := 0
var cover = null
## البناية اللي متحصن بيها، و spotted يعني العدو شايفه
var house = null
var spotted := true
var fire_cd := 0.0
var rocket_cd := 0.0
var scan_cd := 0.0
var still_t := 0.0
var target = null
var ring: MeshInstance3D
var mark: MeshInstance3D
var mark_mat: StandardMaterial3D
var flash_mi: MeshInstance3D
var flash_t := 0.0
var vehicle := false
var turret: Node3D
var gun_tip := Vector3(0.18, 1.15, 0.95)
var tip_z := 1.3
## الجندي الحقيقي (إذا موجود): مشغّل الحركات واسم الحركة الحالية
var anim: AnimationPlayer
var rig: Array = []
var anim_now := ""
var fire_t := 0.0
var throw_t := 0.0
var anim_far := false
var anim_acc := 0.0
var anim_n := 0
## وضع الجسم (واگف، جالس، منبطح) وحركة لمرة وحدة (إصابة، رمي، انبطاح) تمنع الحركات الثانية لحد ما تخلص
const HAND_OFF := ["hit", "chit", "phit"]
const FREE_HAND := ["to_prone", "from_prone", "reload", "creload", "preload"]
var pose := "stand"
var act_t := 0.0
var act_lock := false
var mag := 8
var reload_t := 0.0
var kick := 0.0
var hit_cd := 0.0
var step_t := 0.0
var engaged_t := 0.0
var last_from := Vector3.ZERO
var tip := Vector3(0, 0, -0.4)
var disc: MeshInstance3D
var nade_at = null
## فرقة الآر بي جي: «rifle» أو «rpg» بالإيد، وتعشيق الصاروخ
var arm := "rifle"
var rpg = null
var rocket_t := 0.0
var no_armor_t := 0.0
var swap_t := 0.0
var reload_dur := 2.6
var nade_t := 0.0
## سلاح هذا الجندي (من D.SQUADS حسب دوره بالفرقة)
var wd: Dictionary
var role := "rifle"

func setup(g, s) -> void:
	game = g
	sq = s
	side = s.side
	hp = s.def.hp
	role = s.def.id
	if s.roles.size() > 0:
		role = s.roles[s.members.size() % s.roles.size()]
	wd = s.def
	for d in D.SQUADS:
		if d.id == role: wd = d
	var c: Color = g.col[side]
	vehicle = s.def.vehicle
	if vehicle:
		_build_vehicle(g, c)
	elif Char.available():
		var r: Array = Char.make(c, side, Kit.box(Vector3(0.07, 0.07, 0.75)), role if role in ["mg", "rpg", "sniper", "assault"] else "rifle", s.skin)
		add_child(r[0])
		anim = r[1]
		rig = r.slice(2)
		tip = rig[4]
		rpg = r[8]
		if rig[1] is MeshInstance3D:
			rig[1].material_override = g.smat(Color(0.08, 0.08, 0.08))
		_play("idle")
		gun_tip = Vector3(0.15, 1.35, 0.7)
		# دائرة صغيرة بلون الجيش تحت كل جندي حتى تعرف منو منو
		var tm := CylinderMesh.new()
		tm.top_radius = 0.4
		tm.bottom_radius = 0.4
		tm.height = 0.02
		disc = _mesh(tm, Vector3(0, 0.03, 0), g.smat(Color(c.r, c.g, c.b, 0.55), true))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_build_man(g, c, s)
	var rm := CylinderMesh.new()
	rm.top_radius = 2.2 if vehicle else 0.55
	rm.bottom_radius = rm.top_radius
	rm.height = 0.02
	ring = _mesh(rm, Vector3(0, 0.04, 0), g.smat(Color(1.0, 0.9, 0.2), true))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	var mb := BoxMesh.new()
	mb.size = Vector3(0.3, 0.1, 0.3)
	mark_mat = StandardMaterial3D.new()
	mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark = _mesh(mb, Vector3(0, 2.15, 0), mark_mat)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visible = false
	var fm := SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.28
	flash_mi = _mesh(fm, gun_tip, g.smat(Color(1.0, 0.9, 0.5), true))
	if vehicle:
		remove_child(flash_mi)
		turret.add_child(flash_mi)
		flash_mi.position = Vector3(0, 0.1, tip_z)
	elif anim != null:
		# فلاش الفوهة الحقيقي: لهب نجمي على رأس السلاح نفسه
		remove_child(flash_mi)
		flash_mi.mesh = Char.flash_mesh()
		flash_mi.material_override = null
		flash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig[1].add_child(flash_mi)
		flash_mi.position = tip
	flash_mi.visible = false
	fire_cd = randf()
	mag = int(wd.get("mag", 8))

## همر: جسم، عجلات، ورشاش فوگ يدور لوحده.
func _build_vehicle(g, c: Color) -> void:
	if sq.def.id == "tank":
		if Assets.has(Assets.TANK):
			_real_tank()
		else:
			_build_tank(g, c)
		return
	if Assets.has(Assets.JEEP):
		_real_jeep(g, c)
		return
	var key := "humvee|%d" % side
	var black := Color(0.1, 0.1, 0.1)
	var parts := []
	if not Kit.has(key + "|hull"):
		parts = [[Kit.box(Vector3(2.2, 1.0, 4.2)), Kit.at(Vector3(0, 0.95, 0)), c.darkened(0.25)],
			[Kit.box(Vector3(2.0, 0.7, 2.2)), Kit.at(Vector3(0, 1.8, -0.3)), c.darkened(0.1)]]
		for x in [-1.15, 1.15]:
			for z in [-1.4, 1.4]:
				parts.append([Kit.cyl(0.45, 0.45, 0.35), Kit.at(Vector3(x, 0.45, z), Vector3(0, 0, PI * 0.5)), black])
	_mesh(Kit.merge(key + "|hull", parts), Vector3.ZERO, null)
	turret = Node3D.new()
	turret.position = Vector3(0, 2.3, -0.3)
	add_child(turret)
	var tm := MeshInstance3D.new()
	tm.mesh = Kit.merge(key + "|turret", [[Kit.box(Vector3(0.7, 0.35, 0.7)), Kit.at(Vector3.ZERO), c.darkened(0.4)],
		[Kit.box(Vector3(0.14, 0.14, 1.3)), Kit.at(Vector3(0, 0.1, 0.65)), black]])
	turret.add_child(tm)

## الدبابة الحقيقية (Quaternius Tank2، CC0): البرج والمدفع ينفصلون حتى يدورون لوحدهم.
var tank_anim: AnimationPlayer

func _real_tank() -> void:
	var m := Assets.model(Assets.TANK, side)
	# طولها بالموديل ~17.7 على محور X وواجهتها -X: نصغّرها لـ5 متر وندوّرها لـ+Z
	m.scale = Vector3.ONE * 0.28
	m.rotation.y = PI * 0.5
	add_child(m)
	var tur: Node3D = m.find_child("Tank_Turret", true, false)
	var gun_n: Node3D = m.find_child("Tank_Gun", true, false)
	# الجندي بعده مو داخل المشهد، فنحسب بالإحداثيات المحلية بدل العالمية
	var mt: Transform3D = m.transform
	var tt: Transform3D = mt * tur.transform
	var gt: Transform3D = mt * gun_n.transform
	turret = Node3D.new()
	turret.position = tt * (tur as MeshInstance3D).get_aabb().get_center()
	add_child(turret)
	var inv := Transform3D(Basis(), -turret.position)
	m.remove_child(tur)
	m.remove_child(gun_n)
	turret.add_child(tur)
	turret.add_child(gun_n)
	tur.transform = inv * tt
	gun_n.transform = inv * gt
	# الفوهة: أبعد نقطة للمدفع بإتجاه الأمام
	var ab: AABB = gun_n.transform * (gun_n as MeshInstance3D).get_aabb()
	tip_z = ab.end.z
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		tank_anim = aps[0]

## الجيب (GAZ-67، CC0) ورشاش فوگه.
func _real_jeep(g, c: Color) -> void:
	var m := Assets.model(Assets.JEEP, side)
	m.scale = Vector3.ONE * 1.3
	# واجهة الموديل على -Z، نلفه حتى يمشي لگدام
	m.rotation.y = PI
	add_child(m)
	turret = Node3D.new()
	turret.position = Vector3(0, 2.15, 0.2)
	add_child(turret)
	var real_mg := MeshInstance3D.new()
	real_mg.mesh = Kit.m2()
	if true:
		# رشاش حقيقي على عمود مثبت
		var post := MeshInstance3D.new()
		post.mesh = Kit.merge("jeep_post", [[Kit.cyl(0.05, 0.07, 0.6), Kit.at(Vector3(0, -0.3, 0)), Color(0.12, 0.12, 0.1)],
			[Kit.box(Vector3(0.22, 0.2, 0.3)), Kit.at(Vector3(0.18, 0.0, -0.05)), Color(0.25, 0.27, 0.18)]])
		turret.add_child(post)
		real_mg.position = Vector3(0, 0.08, 0.0)
		real_mg.rotation.y = PI
		turret.add_child(real_mg)
		tip_z = 1.42
		return
	var tm := MeshInstance3D.new()
	tm.mesh = Kit.merge("jeep_mg", [[Kit.box(Vector3(0.35, 0.3, 0.5)), Kit.at(Vector3.ZERO), Color(0.15, 0.15, 0.13)],
		[Kit.box(Vector3(0.1, 0.1, 1.1)), Kit.at(Vector3(0, 0.05, 0.6)), Color(0.06, 0.06, 0.06)],
		[Kit.box(Vector3(0.6, 0.45, 0.05)), Kit.at(Vector3(0, 0.1, 0.25)), c.darkened(0.4)]])
	turret.add_child(tm)

## دبابة: جنازير، جسم واطي، وبرج كبير بمدفع طويل.
func _build_tank(g, c: Color) -> void:
	var key := "tank|%d" % side
	var black := Color(0.12, 0.12, 0.12)
	_mesh(Kit.merge(key + "|hull", [[Kit.box(Vector3(2.8, 1.0, 4.8)), Kit.at(Vector3(0, 0.9, 0)), c.darkened(0.3)],
		[Kit.box(Vector3(0.6, 0.8, 5.0)), Kit.at(Vector3(-1.55, 0.45, 0)), black],
		[Kit.box(Vector3(0.6, 0.8, 5.0)), Kit.at(Vector3(1.55, 0.45, 0)), black]]), Vector3.ZERO, null)
	tip_z = 3.0
	turret = Node3D.new()
	turret.position = Vector3(0, 1.75, -0.2)
	add_child(turret)
	var tm := MeshInstance3D.new()
	tm.mesh = Kit.merge(key + "|turret", [[Kit.box(Vector3(1.9, 0.75, 2.2)), Kit.at(Vector3.ZERO), c.darkened(0.15)],
		[Kit.cyl(0.11, 0.13, 2.2), Kit.at(Vector3(0, 0.1, 1.95), Vector3(PI * 0.5, 0, 0)), black]])
	turret.add_child(tm)

## جندي: جسم وراس وسلاح بمجسم واحد.
func _build_man(g, c: Color, s) -> void:
	var key := "man|%s|%d" % [s.def.id, side]
	var parts := []
	if not Kit.has(key):
		var cap := CapsuleMesh.new()
		cap.radius = 0.3
		cap.height = 1.7
		cap.radial_segments = 10
		cap.rings = 4
		var head := SphereMesh.new()
		head.radius = 0.2
		head.height = 0.32
		head.radial_segments = 10
		head.rings = 5
		var gun := Kit.box(Vector3(0.13, 0.13, 1.1) if role == "mg" else Vector3(0.08, 0.08, 0.8))
		parts = [[cap, Kit.at(Vector3(0, 0.85, 0)), c], [head, Kit.at(Vector3(0, 1.62, 0)), c.darkened(0.45)],
			[gun, Kit.at(Vector3(0.18, 1.15, 0.4)), Color(0.08, 0.08, 0.08)]]
		if role == "rpg":
			parts.append([Kit.cyl(0.08, 0.08, 1.0), Kit.at(Vector3(-0.15, 1.5, -0.1), Vector3(PI * 0.5, 0, 0)), Color(0.3, 0.35, 0.2)])
	_mesh(Kit.merge(key, parts), Vector3.ZERO, null)

func _mesh(m: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = p
	if mat != null:
		mi.material_override = mat
	add_child(mi)
	return mi

func _play(n: String, speed := 1.0, restart := false, blend := 0.2) -> void:
	if anim == null:
		return
	anim.speed_scale = speed
	if n != anim_now or restart:
		anim_now = n
		anim.play("s/" + n, blend)
		if restart:
			anim.seek(0.0, true)

## حركة لمرة وحدة (إصابة، رمي، تبديل وضع). lock يعني الجندي يوگف لحد ما تخلص.
func _act(n: String, dur: float, speed := 1.0, lock := false) -> void:
	if anim == null:
		return
	_play(n, speed, true, 0.12)
	act_t = dur
	act_lock = lock

## الوضع اللي يناسب حالته: منبطح تحت النار الكثيفة، جالس ورا الغطاء أو لما يرمي رشاش.
func _want_pose() -> String:
	if house != null or vehicle:
		return "stand"
	if sq.pinned() and not is_moving():
		return "prone"
	if (cover != null and not is_moving()) or sq.suppressed() or (role == "mg" and still_t > 1.0):
		return "crouch"
	if role == "sniper" and still_t > 1.0:
		return "prone"
	return "stand"

func _gait(v: float) -> String:
	if sq.pinned() or (pose == "crouch" and v < 1.6):
		return "cwalk"
	if v >= 3.0:
		return "run"
	if v >= 1.6:
		return "jog"
	return "walk"

## يختار الحركة حسب حالة الجندي: يركض، يرمي، متخبي، أو واگف.
## حركة رمي القنبلة: تشتغل ثانية وحدة وبعدين ترجع الحركة الطبيعية.
func throw_anim() -> void:
	if anim != null:
		_act("throw", 2.3, 1.3, true)

## يرمي قنبلة: الحركة تبدأ هسه، والقنبلة تطلع من إيده لحظة ما يرميها.
func throw_at(p: Vector3) -> void:
	if anim == null:
		game.fx.grenade(muzzle(), p, side)
		return
	_face(p - position, 1.0)
	throw_anim()
	nade_at = p
	nade_t = Char.THROW_RELEASE / 1.3
	game.fx.sound("yell", position, -6.0)

func _animate(delta: float) -> void:
	if anim == null:
		return
	# اللي ما ينشاف (ضباب أو داخل بناية) ما نحسب حركته
	anim.active = visible
	if not visible:
		return
	# البعيد عن الكاميرا تتحدث حركته كل 4 إطارات بس، ما يبين الفرق وتوفر هواي
	var far: bool = game.cam_rig.cam.global_position.distance_squared_to(position) > 2500.0
	if far != anim_far:
		anim_far = far
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if far else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if far:
		anim_acc += delta
		anim_n += 1
		if anim_n < 4:
			return
		anim.advance(anim_acc)
		anim_acc = 0.0
		anim_n = 0
	kick = maxf(0.0, kick - delta * 9.0)
	if act_t > 0.0:
		act_t -= delta
	else:
		act_lock = false
		_choose_anim(delta)
	if rig[5] != null:
		# الطريقة الجديدة: السلاح بالإيد اليمنى، واليسرى على الواقية إلا بالحركات اللي تتركه بيها
		rig[5].kick = kick
		rig[5].mode = 2 if anim_now == "throw" else (1 if reload_t > 0.0 or anim_now in FREE_HAND or anim_now in HAND_OFF else 0)
	else:
		Char.aim_gun(rig[0], rig[1], rig[2], rig[3], kick, 2 if anim_now == "throw" else (1 if reload_t > 0.0 or anim_now in FREE_HAND else 0))

func _choose_anim(delta: float) -> void:
	var want := _want_pose()
	# الانبطاح والگعدة منه لازم يمرون بحركة انتقال
	if want == "prone" and pose != "prone":
		pose = "prone"
		_act("to_prone", 1.2, 1.5, true)
		return
	if want != "prone" and pose == "prone":
		pose = "crouch"
		_act("from_prone", 1.0, 1.8, true)
		return
	pose = want
	if is_moving():
		var v := _speed()
		var g := _gait(v)
		var k: float = clampf(v / Char.GAIT[g], 0.6, 1.7)
		_play(g, k)
		_steps(delta, g, k)
		return
	var pre: String = {"stand": "", "crouch": "c", "prone": "p"}[pose]
	if reload_t > 0.0:
		var rn: String = pre + "reload"
		_play(rn, Char.length(rn) / reload_dur)
	elif fire_t > 0.0 and anim_now in ["fire", "cfire", "pfire"]:
		pass
	elif pose == "prone":
		_play("prone")
	elif pose == "crouch":
		_play("caim" if target != null else "crouch")
	elif target != null:
		# واگف ومصوّب: آخر صورة من حركة الرمي هي وضعية التصويب
		if anim_now != "fire":
			_play("fire", 1.0, true, 0.25)
	else:
		_play("idle")

## صوت الخطوات: بس للقريبين من الكاميرا
func _steps(delta: float, g: String, k: float) -> void:
	step_t -= delta * k
	if step_t > 0.0:
		return
	step_t = Char.length(g) * 0.5
	if game.cam_rig.cam.global_position.distance_squared_to(position) < 1600.0:
		game.fx.sound("step", position, -16.0 if g != "run" else -12.0)

## حركة الرمي لكل طلقة: من البداية، وتوگف على آخر صورة (وضعية التصويب) لحد الطلقة الجاية.
func _shot_anim() -> void:
	kick = 1.0
	if anim == null or act_t > 0.0 or is_moving() or reload_t > 0.0:
		return
	var n: String = {"stand": "fire", "crouch": "cfire", "prone": "pfire"}[pose]
	var sp := 1.0 if n == "fire" else (2.4 if n == "cfire" else 1.6)
	if role == "mg" and n == "cfire":
		sp = 1.0
	_play(n, sp, true, 0.08)

func _start_reload() -> void:
	reload_dur = D.RELOAD
	reload_t = D.RELOAD
	mag = int(wd.get("mag", 8))
	if visible:
		game.fx.sound("reload", position, -10.0)

## الآر بي جي: يطلّعه بس لما يشوف آلية أو مبنى، ويرمي، ويعشّق صاروخ جديد بوقت حقيقي
func _rpg_tick(delta: float, armored_t: bool) -> void:
	if not armored_t:
		return
	no_armor_t = 0.0
	if arm == "rifle":
		if swap_t <= 0.0 and reload_t <= 0.0 and not is_moving() and not act_lock:
			_swap_to("rpg")
		return
	var tdv: Vector3 = target.position - position
	var facing: bool = absf(angle_difference(rotation.y, atan2(tdv.x, tdv.z))) < 0.3
	if rocket_t <= 0.0 and swap_t <= 0.0 and facing and not act_lock and not is_moving() and rocket_cd <= 0.0:
		rocket_cd = 0.5
		game.fire_rocket(self, target, wd.at)
		if rpg.head != null:
			rpg.head.visible = false
		rocket_t = D.RPG_RELOAD
		# يعشّق صاروخ جديد: نفس حركة التعبئة بس أبطأ
		reload_dur = D.RPG_RELOAD
		reload_t = D.RPG_RELOAD
		if visible:
			game.fx.sound("reload", position, -12.0)

func _rpg_idle(delta: float) -> void:
	swap_t -= delta
	if rocket_t > 0.0:
		rocket_t -= delta
		if rocket_t <= 0.0 and rpg.head != null:
			rpg.head.visible = true
	if arm == "rpg":
		no_armor_t += delta
		if no_armor_t > 3.0 and rocket_t <= 0.0 and swap_t <= 0.0 and not act_lock:
			_swap_to("rifle")

func _swap_to(w: String) -> void:
	arm = w
	swap_t = D.SWAP
	no_armor_t = 0.0
	var gr = rig[5]
	if w == "rpg":
		gr.swap(rpg.node, rpg.fore, rpg.lift, rpg.rifle, Char.BACK_RIFLE)
		rig[1] = rpg.node
		tip = rpg.muzzle
	else:
		gr.swap(rpg.rifle, rpg.rifle_fore, Vector3.ZERO, rpg.node, Char.BACK_RPG)
		rig[1] = rpg.rifle
		tip = rpg.rifle_muzzle
	flash_mi.get_parent().remove_child(flash_mi)
	rig[1].add_child(flash_mi)
	flash_mi.position = tip
	# حركة قصيرة وهو يبدّل (الإيد اليسرى تترك لحظة)
	act_t = D.SWAP
	act_lock = true
	reload_dur = D.SWAP
	if visible:
		game.fx.sound("reload", position, -14.0)

func backblast() -> Vector3:
	return (rig[1] as Node3D).global_transform * Vector3(0, 0, 0.75)

## قذيفة الآر بي جي اللي تطير: نسخة من رأس الصاروخ اللي على القاذف
func rocket_proj() -> Node3D:
	if rpg == null or rpg.head == null:
		return null
	var h := Node3D.new()
	var m: Node3D = rpg.head.duplicate()
	m.visible = true
	m.transform = Transform3D(m.transform.basis, m.transform.origin - rpg.muzzle)
	h.add_child(m)
	return h

func weapon() -> Dictionary:
	return wd

## سلاح ضد الدروع (آر بي جي)، أو null
func at_weapon():
	return wd.get("at")

func reach() -> float:
	return wd.reach + (3.0 if house != null else 0.0)

func own_rids() -> Array[RID]:
	var r: Array[RID] = []
	if house != null:
		r.append(house.body.get_rid())
	return r

func is_moving() -> bool:
	return path_i < path.size()

func aim_point() -> Vector3:
	return position + Vector3(0, 1.5 if house != null else 1.1, 0)

func muzzle() -> Vector3:
	if vehicle:
		return turret.to_global(Vector3(0, 0.1, tip_z))
	if anim != null:
		return rig[1].global_transform * tip
	return to_global(gun_tip)

func acc_mult() -> float:
	var m := 1.0
	if is_moving():
		m *= 0.8 if role == "assault" or vehicle else 0.5
	if sq.pinned():
		m *= 0.5
	elif sq.suppressed():
		m *= 0.75
	return m

## الغطاء يحمي بس من الجهة اللي وراه.
func cover_mult(from: Vector3) -> float:
	if house != null:
		return D.COVER.house
	if vehicle or cover == null or is_moving():
		return 1.0
	var d := from - position
	d.y = 0.0
	if d.normalized().dot(cover.n) < -0.3:
		return D.COVER[cover.kind]
	return 1.0

func suppress(v: float) -> void:
	sq.add_sup(v * (0.5 if house != null else 1.0))

func go(p: PackedVector3Array, c) -> void:
	path = p
	path_i = 1 if p.size() > 1 else 0
	cover = c

func release_cover() -> void:
	if cover != null:
		cover.by = null
	cover = null

func flash() -> void:
	flash_t = 0.05
	flash_mi.visible = true
	if anim != null:
		flash_mi.rotation.z = randf() * TAU
		flash_mi.scale = Vector3.ONE * randf_range(0.8, 1.3)
	_shot_anim()

func _speed() -> float:
	var v: float = sq.def.speed
	if sq.retreating:
		return v * 1.5
	# يتقدم وهو يرمي: يمشي أبطأ
	if target != null and not vehicle:
		v *= 0.6
	if sq.pinned():
		return v * 0.3
	if sq.suppressed():
		return v * 0.7
	return v

func tick(delta: float) -> void:
	if dead:
		return
	hit_cd -= delta
	if reload_t > 0.0:
		reload_t -= delta
	if nade_at != null:
		nade_t -= delta
		if nade_t <= 0.0:
			# القنبلة تطلع من إيده اليمنى
			var hp3: Vector3 = (rig[0] as Skeleton3D).global_transform * (rig[0] as Skeleton3D).get_bone_global_pose(rig[2]).origin
			game.fx.grenade(hp3, nade_at, side)
			nade_at = null
	if act_lock and act_t > 0.0:
		pass
	elif is_moving():
		still_t = 0.0
		var p := path[path_i]
		var d := p - position
		d.y = 0.0
		var l := d.length()
		if l < 0.12:
			path_i += 1
		else:
			position += d / l * minf(_speed() * delta, l)
			if target == null or vehicle:
				_face(d, delta)
	else:
		still_t += delta
	scan_cd -= delta
	if scan_cd <= 0.0:
		scan_cd = 0.35 + randf() * 0.2
		target = null if sq.retreating else game.find_target(self)
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	if tank_anim != null:
		if is_moving():
			if not tank_anim.is_playing():
				tank_anim.play(Array(tank_anim.get_animation_list()).filter(func(a): return a.ends_with("Forward"))[0])
		elif tank_anim.is_playing():
			tank_anim.stop()
	if target != null and vehicle:
		var td: Vector3 = target.position - position
		turret.rotation.y = lerp_angle(turret.rotation.y, atan2(td.x, td.z) - rotation.y, minf(1.0, 8.0 * delta))
	elif vehicle:
		turret.rotation.y = lerp_angle(turret.rotation.y, 0.0, minf(1.0, 3.0 * delta))
	if target != null:
		if not vehicle:
			_face(target.position - position, delta)
		fire_cd -= delta
		# الرشاش يحتاج ينصب قبل ما يرمي
		var can := still_t >= 1.5 if role in ["mg", "sniper"] else true
		var at = wd.get("at")
		var armored_t: bool = game.armored(target)
		rocket_cd -= delta
		if rpg != null:
			_rpg_tick(delta, armored_t)
		elif at != null and (armored_t or at.get("vs_inf", false)):
			# الجندي لازم يوگف حتى يرمي الصاروخ، الدبابة ترمي وهي ماشية
			if rocket_cd <= 0.0 and (vehicle or not is_moving()):
				rocket_cd = randf_range(at.cd.x, at.cd.y) * (1.5 if sq.pinned() else 1.0)
				game.fire_rocket(self, target, at)
		# ما يرمي إلا لما يكون مواجه الهدف، وما يكون يبدّل المخزن أو يسوي حركة ثانية
		var tdv: Vector3 = target.position - position
		var facing: bool = vehicle or absf(angle_difference(rotation.y, atan2(tdv.x, tdv.z))) < 0.35
		var free: bool = vehicle or (reload_t <= 0.0 and not act_lock and nade_at == null)
		if not armored_t and can and fire_cd <= 0.0 and facing and free and arm == "rifle" and swap_t <= 0.0:
			var cd: Vector2 = wd.cd
			fire_cd = randf_range(cd.x, cd.y) * (1.6 if sq.pinned() else 1.0)
			if engaged_t <= 0.0 and randf() < 0.25:
				game.fx.sound("yell", position, -8.0)
			engaged_t = 6.0
			game.shoot(self, target)
			fire_t = 1.2
			if not vehicle and anim != null:
				mag -= 1
				if mag <= 0:
					_start_reload()
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
	fire_t -= delta
	engaged_t -= delta
	if rpg != null:
		_rpg_idle(delta)
	# بدون هدف ومخزنه ناقص: يعبّي على راحته
	if target == null and anim != null and reload_t <= 0.0 and mag < int(wd.get("mag", 8)) / 2 and not is_moving():
		_start_reload()
	_animate(delta)
	ring.visible = game.selected == sq
	if sq.pinned():
		mark.visible = true
		mark_mat.albedo_color = Color(1.0, 0.2, 0.15)
	elif sq.suppressed():
		mark.visible = true
		mark_mat.albedo_color = Color(1.0, 0.6, 0.1)
	else:
		mark.visible = false

func _face(d: Vector3, delta: float) -> void:
	if Vector2(d.x, d.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, 10.0 * delta))

## الدرع: الرصاص والانفجار يتقللون حسب الآلية، والصواريخ المضادة (at) كاملة.
func damage(v: float, explosive := false, at := false) -> void:
	if dead:
		return
	var arm = sq.def.get("armor")
	if arm != null and not at:
		v *= arm.blast if explosive else arm.bullet
	hp -= v
	if hp <= 0.0:
		_die()
		return
	if anim != null and hit_cd <= 0.0 and act_t <= 0.0 and not is_moving() and randf() < 0.55:
		hit_cd = 1.6
		var hn: String = {"stand": "hit", "crouch": "chit", "prone": "phit"}[pose]
		_act(hn, 0.75, 1.5)
		if visible and randf() < 0.5:
			game.fx.sound("pain", position, -8.0)

## السلاح يطيح من إيده للگاع
func _drop_gun() -> void:
	if rig[5] != null:
		rig[5].mode = 3
	var g: Node3D = rig[1]
	var gt: Transform3D = g.global_transform
	g.get_parent().remove_child(g)
	game.add_child(g)
	g.global_transform = gt
	var yaw := randf() * TAU
	var flat := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.0)
	var land := Vector3(gt.origin.x, 0.06, gt.origin.z) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	var tw := g.create_tween()
	tw.set_parallel(true)
	tw.tween_property(g, "global_position", land, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(g, "global_basis", flat, 0.45)
	tw.chain().tween_interval(15.0)
	tw.chain().tween_callback(g.queue_free)

func _die() -> void:
	dead = true
	release_cover()
	ring.visible = false
	mark.visible = false
	flash_mi.visible = false
	game.on_death(self)
	if vehicle:
		game.fx.boom(position)
		for ch in find_children("*", "MeshInstance3D", true, false):
			ch.material_override = game.smat(Color(0.12, 0.11, 0.1))
		var tv := create_tween()
		tv.tween_interval(8.0)
		tv.tween_callback(queue_free)
		return
	if anim != null:
		anim.active = true
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		anim_now = ""
		nade_at = null
		if disc != null:
			disc.visible = false
		_drop_gun()
		var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
		var from := last_from - position
		from.y = 0.0
		var back := from.length() > 0.1 and from.normalized().dot(fwd) < -0.3
		match pose:
			"prone":
				_play("phit", 0.7, true)
			"crouch":
				_play("cdie", 1.0, true)
			_:
				_play("die_back" if back else ("die1" if randf() < 0.5 else "die2"), 1.0, true)
		if visible:
			game.fx.sound("pain", position, -4.0)
		# الجثة تبقى شوية، وبعدين تنزل بالأرض وتختفي
		var ta := create_tween()
		ta.tween_interval(14.0)
		ta.tween_property(self, "position:y", -0.7, 2.0)
		ta.tween_callback(queue_free)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.35)
	tw.tween_property(self, "position:y", 0.3, 0.35)
	tw.chain().tween_interval(5.0)
	tw.chain().tween_callback(queue_free)
