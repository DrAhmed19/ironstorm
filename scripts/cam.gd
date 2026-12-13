extends Node3D
## كاميرا مائلة: سحب، تكبير، تدوير — بحركة ناعمة.

const MIN_D := 14.0
const MAX_D := 75.0
const LIMIT := 60.0

var cam: Camera3D
var yaw := deg_to_rad(-45.0)
var t_yaw := yaw
var dist := 40.0
var t_dist := 40.0
var t_pos := Vector3.ZERO
var min_d := MIN_D

func setup(p: Vector3) -> void:
	position = p
	t_pos = p
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_apply()

func _process(delta: float) -> void:
	var k := 1.0 - exp(-12.0 * delta)
	position = position.lerp(t_pos, k)
	dist = lerpf(dist, t_dist, k)
	yaw = lerp_angle(yaw, t_yaw, k)
	_apply()

func _apply() -> void:
	rotation.y = yaw
	var pitch := deg_to_rad(lerpf(30.0 if dist < MIN_D else 42.0, 62.0, clampf((dist - MIN_D) / (MAX_D - MIN_D), 0.0, 1.0)))
	cam.position = Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist)
	cam.rotation = Vector3(-pitch, 0.0, 0.0)

func pan(rel: Vector2) -> void:
	var vh := get_viewport().get_visible_rect().size.y
	var upp := 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) / vh
	var b := Basis(Vector3.UP, t_yaw)
	t_pos -= b.x * rel.x * upp
	t_pos += -b.z * rel.y * upp * 1.3
	t_pos.x = clampf(t_pos.x, -LIMIT, LIMIT)
	t_pos.z = clampf(t_pos.z, -LIMIT, LIMIT)

func zoom(f: float) -> void:
	t_dist = clampf(t_dist / f, min_d, MAX_D)

func turn(a: float) -> void:
	t_yaw += a
