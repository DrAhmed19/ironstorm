extends Node3D
## مبنى: مقر، ثكنة، رشاش ثابت، أو ساتر. الرصاص يأثر عليه قليل، والقنابل تهدمه.

const D := preload("res://scripts/defs.gd")

var game
var kind := ""
var side := 0
var hp := 100.0
var max_hp := 100.0
var dead := false
var size := Vector3.ONE
var body: StaticBody3D
var spots: Array = []
var bar: MeshInstance3D
var gun: Node3D
var flash_mi: MeshInstance3D
var flash_t := 0.0
var fire_cd := 1.0
var scan_cd := 0.0
var target = null

func setup(g, k: String, s: int, d: Dictionary) -> void:
	game = g
	kind = k
	side = s
	hp = d.hp
	max_hp = d.hp
	size = d.size

func make_visuals() -> void:
	bar = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(minf(size.x, 5.0), 0.18, 0.18)
	bar.mesh = bm
	bar.position.y = size.y + 1.2
	bar.material_override = game.smat(game.col[side], true)
	bar.visible = false
	add_child(bar)
	if kind != "turret":
		return
	gun = Node3D.new()
	gun.position.y = size.y + 0.25
	add_child(gun)
	var bb := BoxMesh.new()
	bb.size = Vector3(0.18, 0.18, 1.6)
	var barrel := MeshInstance3D.new()
	barrel.mesh = bb
	barrel.position.z = 0.6
	barrel.material_override = game.smat(Color(0.08, 0.08, 0.08))
	gun.add_child(barrel)
	flash_mi = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.22
	fm.height = 0.44
	flash_mi.mesh = fm
	flash_mi.position.z = 1.45
	flash_mi.material_override = game.smat(Color(1.0, 0.9, 0.5), true)
	flash_mi.visible = false
	gun.add_child(flash_mi)
	gun.rotation.y = atan2(-position.x, -position.z)

func radius() -> float:
	return maxf(size.x, size.z) * 0.5

func at_weapon():
	return null

func reach() -> float:
	return D.TURRET_W.reach

func weapon() -> Dictionary:
	return D.TURRET_W

func acc_mult() -> float:
	return 1.0

func own_rids() -> Array[RID]:
	var r: Array[RID] = [body.get_rid()]
	return r

func is_moving() -> bool:
	return false

func cover_mult(_from: Vector3) -> float:
	return 1.0

func suppress(_v: float) -> void:
	pass

func aim_point() -> Vector3:
	return position + Vector3(0, size.y * 0.6, 0)

func muzzle() -> Vector3:
	return gun.to_global(Vector3(0, 0, 1.45)) if gun != null else position + Vector3(0, size.y, 0)

func flash() -> void:
	if flash_mi != null:
		flash_t = 0.06
		flash_mi.visible = true

func tick(delta: float) -> void:
	if kind != "turret" or dead:
		return
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
	scan_cd -= delta
	if scan_cd <= 0.0:
		scan_cd = 0.4
		target = game.find_target(self)
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	if target == null:
		return
	var d: Vector3 = target.position - position
	gun.rotation.y = lerp_angle(gun.rotation.y, atan2(d.x, d.z), minf(1.0, 6.0 * delta))
	fire_cd -= delta
	if fire_cd <= 0.0:
		var cd: Vector2 = D.TURRET_W.cd
		fire_cd = randf_range(cd.x, cd.y)
		game.shoot(self, target)

func damage(v: float, explosive := false, _at := false) -> void:
	if dead:
		return
	hp -= v * (1.0 if explosive else 0.25)
	bar.visible = true
	bar.scale.x = clampf(hp / max_hp, 0.02, 1.0)
	if hp <= 0.0:
		dead = true
		game.on_structure_death(self)
