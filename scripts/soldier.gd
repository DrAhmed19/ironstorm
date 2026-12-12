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

func setup(g, s) -> void:
	game = g
	sq = s
	side = s.side
	hp = s.def.hp
	var c: Color = g.col[side]
	vehicle = s.def.vehicle
	if vehicle:
		_build_vehicle(g, c)
	elif Char.available():
		var r: Array = Char.make(c, side, Kit.box(Vector3(0.07, 0.07, 0.75)), s.def.id if s.def.id in ["mg", "rpg"] else "rifle")
		add_child(r[0])
		anim = r[1]
		rig = r.slice(2)
		if rig[1] is MeshInstance3D:
			rig[1].material_override = g.smat(Color(0.08, 0.08, 0.08))
		_play("idle")
		gun_tip = Vector3(0.15, 1.35, 0.7)
		# دائرة صغيرة بلون الجيش تحت كل جندي حتى تعرف منو منو
		var tm := CylinderMesh.new()
		tm.top_radius = 0.4
		tm.bottom_radius = 0.4
		tm.height = 0.02
		var td := _mesh(tm, Vector3(0, 0.03, 0), g.smat(Color(c.r, c.g, c.b, 0.55), true))
		td.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	mark.visible = false
	var fm := SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.28
	flash_mi = _mesh(fm, gun_tip, g.smat(Color(1.0, 0.9, 0.5), true))
	if vehicle:
		remove_child(flash_mi)
		turret.add_child(flash_mi)
		flash_mi.position = Vector3(0, 0.1, tip_z)
	flash_mi.visible = false
	fire_cd = randf()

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
		var gun := Kit.box(Vector3(0.13, 0.13, 1.1) if s.def.id == "mg" else Vector3(0.08, 0.08, 0.8))
		parts = [[cap, Kit.at(Vector3(0, 0.85, 0)), c], [head, Kit.at(Vector3(0, 1.62, 0)), c.darkened(0.45)],
			[gun, Kit.at(Vector3(0.18, 1.15, 0.4)), Color(0.08, 0.08, 0.08)]]
		if s.def.id == "rpg":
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

func _play(n: String, speed := 1.0) -> void:
	if anim == null:
		return
	anim.speed_scale = speed
	if n != anim_now:
		anim_now = n
		anim.play("s/" + n, 0.2)

## يختار الحركة حسب حالة الجندي: يركض، يرمي، متخبي، أو واگف.
## حركة رمي القنبلة: تشتغل ثانية وحدة وبعدين ترجع الحركة الطبيعية.
func throw_anim() -> void:
	if anim != null:
		_play("throw")
		throw_t = 1.0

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
	if throw_t > 0.0:
		throw_t -= delta
	elif is_moving():
		_play("run", clampf(_speed() / 3.6, 0.5, 1.6))
	elif fire_t > 0.0:
		_play("fire")
	elif cover != null:
		_play("crouch")
	else:
		_play("idle")
	Char.aim_gun(rig[0], rig[1], rig[2], rig[3])

func weapon() -> Dictionary:
	return sq.def

## سلاح ضد الدروع (آر بي جي)، أو null
func at_weapon():
	return sq.def.get("at")

func reach() -> float:
	return sq.def.reach + (3.0 if house != null else 0.0)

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
	return to_global(gun_tip)

func acc_mult() -> float:
	var m := 1.0
	if is_moving():
		m *= 0.8 if sq.def.id == "assault" or vehicle else 0.5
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
	flash_t = 0.06
	flash_mi.visible = true

func _speed() -> float:
	var v: float = sq.def.speed
	if sq.retreating:
		return v * 1.5
	if sq.pinned():
		return v * 0.3
	if sq.suppressed():
		return v * 0.7
	return v

func tick(delta: float) -> void:
	if dead:
		return
	if is_moving():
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
		var can := still_t >= 1.5 if sq.def.id == "mg" else true
		var at = sq.def.get("at")
		var armored_t: bool = game.armored(target)
		rocket_cd -= delta
		if at != null and (armored_t or at.get("vs_inf", false)):
			# الجندي لازم يوگف حتى يرمي الصاروخ، الدبابة ترمي وهي ماشية
			if rocket_cd <= 0.0 and (vehicle or not is_moving()):
				rocket_cd = randf_range(at.cd.x, at.cd.y) * (1.5 if sq.pinned() else 1.0)
				game.fire_rocket(self, target, at)
		if not armored_t and can and fire_cd <= 0.0:
			var cd: Vector2 = sq.def.cd
			fire_cd = randf_range(cd.x, cd.y) * (1.6 if sq.pinned() else 1.0)
			game.shoot(self, target)
			fire_t = 1.2
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
	fire_t -= delta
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
		_play("die1" if randf() < 0.5 else "die2")
		var ta := create_tween()
		ta.tween_interval(6.0)
		ta.tween_callback(queue_free)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.35)
	tw.tween_property(self, "position:y", 0.3, 0.35)
	tw.chain().tween_interval(5.0)
	tw.chain().tween_callback(queue_free)
