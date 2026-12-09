extends Node3D
## مبنى: مقر، ثكنة، برج رشاش، أو ساتر. ينضرب ويتهدم.

var game
var kind := ""
var side := 0
var hp := 100.0
var max_hp := 100.0
var dead := false
var size := Vector3.ONE
var body: StaticBody3D
var spots: Array = []
var sq := {"type": 1, "sup": 0.0, "retreat": false}
var bar: MeshInstance3D
var flash_mi: MeshInstance3D
var flash_t := 0.0
var fire_cd := 1.0
var scan_cd := 0.0
var target = null

func is_moving() -> bool:
	return false

func pinned() -> bool:
	return false

func protected_from(_p: Vector3) -> bool:
	return false

func muzzle() -> Vector3:
	return position + Vector3(0, size.y + 0.4, 0)

func flash() -> void:
	flash_t = 0.06
	flash_mi.visible = true

func setup_visuals() -> void:
	bar = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(minf(size.x, 5.0), 0.18, 0.18)
	bar.mesh = bm
	bar.position.y = size.y + 1.2
	bar.material_override = game.smat(game.col[side], true)
	bar.visible = false
	add_child(bar)
	flash_mi = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.3
	fm.height = 0.6
	flash_mi.mesh = fm
	flash_mi.position.y = size.y + 0.4
	flash_mi.material_override = game.smat(Color(1.0, 0.9, 0.5), true)
	flash_mi.visible = false
	add_child(flash_mi)

func tick(delta: float) -> void:
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			flash_mi.visible = false
	if kind != "turret" or dead:
		return
	scan_cd -= delta
	if scan_cd <= 0.0:
		scan_cd = 0.4
		target = game.find_target(self)
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	fire_cd -= delta
	if target != null and fire_cd <= 0.0:
		fire_cd = randf_range(0.3, 0.55)
		game.shoot(self, target)

func damage(v: float) -> void:
	if dead:
		return
	hp -= v
	bar.visible = true
	bar.scale.x = clampf(hp / max_hp, 0.02, 1.0)
	if hp <= 0.0:
		dead = true
		game.on_structure_death(self)
