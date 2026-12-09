extends Node3D
## جندي واحد: يمشي بالمسار، يلتجئ للغطاء، ويرمي على أقرب عدو.

const SPEED := 3.6

var game
var sq: Dictionary
var side := 0
var hp := 100.0
var dead := false
var path := PackedVector3Array()
var path_i := 0
var cover_idx := -1
var cover_normal := Vector3.ZERO
var fire_cd := 0.0
var scan_cd := 0.0
var target = null
var ring: MeshInstance3D
var pin_mi: MeshInstance3D
var flash_mi: MeshInstance3D
var flash_t := 0.0

func setup(g, s: Dictionary, sd: int, c: Color) -> void:
	game = g
	sq = s
	side = sd
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.7
	body.mesh = cap
	body.position.y = 0.85
	body.material_override = g.smat(c)
	add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.2
	hm.height = 0.3
	head.mesh = hm
	head.position.y = 1.62
	head.material_override = g.smat(c.darkened(0.45))
	add_child(head)
	var gun := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.08, 0.08, 0.8)
	gun.mesh = gm
	gun.position = Vector3(0.18, 1.15, 0.35)
	gun.material_override = g.smat(Color(0.08, 0.08, 0.08))
	add_child(gun)
	ring = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.55
	rm.bottom_radius = 0.55
	rm.height = 0.02
	ring.mesh = rm
	ring.position.y = 0.04
	ring.material_override = g.smat(Color(1.0, 0.9, 0.2), true)
	ring.visible = false
	add_child(ring)
	flash_mi = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.28
	flash_mi.mesh = fm
	flash_mi.position = Vector3(0.18, 1.15, 0.82)
	flash_mi.material_override = g.smat(Color(1.0, 0.9, 0.5), true)
	flash_mi.visible = false
	add_child(flash_mi)
	pin_mi = MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.3, 0.1, 0.3)
	pin_mi.mesh = pb
	pin_mi.position.y = 2.1
	pin_mi.material_override = g.smat(Color(1.0, 0.55, 0.1), true)
	pin_mi.visible = false
	add_child(pin_mi)
	fire_cd = randf()

func is_moving() -> bool:
	return path_i < path.size()

func in_cover() -> bool:
	return cover_idx >= 0 and not is_moving()

func protected_from(p: Vector3) -> bool:
	if not in_cover():
		return false
	var d := p - position
	d.y = 0.0
	return d.normalized().dot(cover_normal) < -0.3

func muzzle() -> Vector3:
	return to_global(Vector3(0.18, 1.15, 0.8))

func go(p: PackedVector3Array, ci: int) -> void:
	path = p
	path_i = 1 if p.size() > 1 else 0
	cover_idx = ci
	cover_normal = game.cover_spots[ci].n if ci >= 0 else Vector3.ZERO

func release_cover() -> void:
	if cover_idx >= 0:
		game.cover_spots[cover_idx].by = null
	cover_idx = -1

func flash() -> void:
	flash_t = 0.06
	flash_mi.visible = true

func tick(delta: float) -> void:
	if dead:
		return
	if is_moving():
		var p := path[path_i]
		var d := p - position
		d.y = 0.0
		var l := d.length()
		if l < 0.12:
			path_i += 1
		else:
			position += d / l * minf(SPEED * speed_mult() * delta, l)
			if target == null:
				_face(d, delta)
	scan_cd -= delta
	if scan_cd <= 0.0:
		scan_cd = 0.4 + randf() * 0.2
		target = null if sq.retreat else game.find_target(self)
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	if target != null:
		_face(target.position - position, delta)
		fire_cd -= delta
		if fire_cd <= 0.0:
			var t: Dictionary = game.TYPES[sq.type]
			fire_cd = randf_range(t.cd.x, t.cd.y) * (1.6 if pinned() else 1.0)
			game.shoot(self, target)
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
	ring.visible = game.selected == sq
	pin_mi.visible = pinned()

func pinned() -> bool:
	return not sq.retreat and sq.sup >= 50.0

func speed_mult() -> float:
	if sq.retreat:
		return 1.6
	return 0.35 if pinned() else 1.0

func _face(d: Vector3, delta: float) -> void:
	if Vector2(d.x, d.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, 10.0 * delta))

func damage(v: float) -> void:
	if dead:
		return
	hp -= v
	if hp <= 0.0:
		_die()

func _die() -> void:
	dead = true
	release_cover()
	ring.visible = false
	pin_mi.visible = false
	flash_mi.visible = false
	game.on_death(self)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.35)
	tw.tween_property(self, "position:y", 0.3, 0.35)
	tw.chain().tween_interval(5.0)
	tw.chain().tween_callback(queue_free)
