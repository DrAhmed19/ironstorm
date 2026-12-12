extends Node3D
## جندي: يمشي بالمسار، يلتجئ للغطاء، ويرمي على أقرب عدو يشوفه.

const D := preload("res://scripts/defs.gd")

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

func setup(g, s) -> void:
	game = g
	sq = s
	side = s.side
	hp = s.def.hp
	var c: Color = g.col[side]
	vehicle = s.def.vehicle
	if vehicle:
		_build_vehicle(g, c)
	else:
		_build_man(g, c, s)
	var rm := CylinderMesh.new()
	rm.top_radius = 2.2 if vehicle else 0.55
	rm.bottom_radius = rm.top_radius
	rm.height = 0.02
	ring = _mesh(rm, Vector3(0, 0.04, 0), g.smat(Color(1.0, 0.9, 0.2), true))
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
		flash_mi.position = Vector3(0, 0.1, 1.3)
	flash_mi.visible = false
	fire_cd = randf()

## همر: جسم، عجلات، ورشاش فوگ يدور لوحده.
func _build_vehicle(g, c: Color) -> void:
	var body := BoxMesh.new()
	body.size = Vector3(2.2, 1.0, 4.2)
	_mesh(body, Vector3(0, 0.95, 0), g.smat(c.darkened(0.25)))
	var cab := BoxMesh.new()
	cab.size = Vector3(2.0, 0.7, 2.2)
	_mesh(cab, Vector3(0, 1.8, -0.3), g.smat(c.darkened(0.1)))
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.45
	wheel.bottom_radius = 0.45
	wheel.height = 0.35
	for x in [-1.15, 1.15]:
		for z in [-1.4, 1.4]:
			var w := _mesh(wheel, Vector3(x, 0.45, z), g.smat(Color(0.1, 0.1, 0.1)))
			w.rotation.z = PI * 0.5
	turret = Node3D.new()
	turret.position = Vector3(0, 2.3, -0.3)
	add_child(turret)
	var tb := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.7, 0.35, 0.7)
	tb.mesh = tbm
	tb.material_override = g.smat(c.darkened(0.4))
	turret.add_child(tb)
	var barrel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, 1.3)
	barrel.mesh = bm
	barrel.position = Vector3(0, 0.1, 0.65)
	barrel.material_override = g.smat(Color(0.08, 0.08, 0.08))
	turret.add_child(barrel)

func _build_man(g, c: Color, s) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	_mesh(cap, Vector3(0, 0.85, 0), g.smat(c))
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.32
	_mesh(head, Vector3(0, 1.62, 0), g.smat(c.darkened(0.45)))
	var gun := BoxMesh.new()
	gun.size = Vector3(0.13, 0.13, 1.1) if s.def.id == "mg" else Vector3(0.08, 0.08, 0.8)
	_mesh(gun, Vector3(0.18, 1.15, 0.4), g.smat(Color(0.08, 0.08, 0.08)))

func _mesh(m: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = p
	mi.material_override = mat
	add_child(mi)
	return mi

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
		return turret.to_global(Vector3(0, 0.1, 1.3))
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
		rocket_cd -= delta
		if at != null and game.armored(target):
			# الصاروخ يحتاج يوگف حتى يرمي
			if rocket_cd <= 0.0 and not is_moving():
				rocket_cd = randf_range(at.cd.x, at.cd.y) * (1.5 if sq.pinned() else 1.0)
				game.fire_rocket(self, target, at)
		elif can and fire_cd <= 0.0:
			var cd: Vector2 = sq.def.cd
			fire_cd = randf_range(cd.x, cd.y) * (1.6 if sq.pinned() else 1.0)
			game.shoot(self, target)
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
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

func damage(v: float, explosive := false) -> void:
	if dead:
		return
	hp -= v * (D.ARMOR_SMALL_ARMS if vehicle and not explosive else 1.0)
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
		for ch in get_children():
			if ch is MeshInstance3D:
				ch.material_override = game.smat(Color(0.12, 0.11, 0.1))
		var tv := create_tween()
		tv.tween_interval(8.0)
		tv.tween_callback(queue_free)
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.35)
	tw.tween_property(self, "position:y", 0.3, 0.35)
	tw.chain().tween_interval(5.0)
	tw.chain().tween_callback(queue_free)
