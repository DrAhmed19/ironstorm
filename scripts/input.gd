extends Node
## اللمس والفأرة: الكاميرا، اختيار الفرقة، أوامر الحركة، ووضع المباني مع معاينة.

const D := preload("res://scripts/defs.gd")

var game
var touches := {}
var tap_start := Vector2.ZERO
var tap_moved := false
var multi := false
var mouse_down := false
var rmouse_down := false
var placing := ""
var place_p := Vector3.ZERO
var place_set := false
var ghost: MeshInstance3D
var ghost_mat: StandardMaterial3D

func setup(g) -> void:
	game = g
	ghost = MeshInstance3D.new()
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.visible = false
	g.add_child(ghost)

func start_place(kind: String) -> void:
	placing = kind
	place_set = false
	var bm := BoxMesh.new()
	bm.size = D.BUILD[kind].size
	ghost.mesh = bm
	ghost.visible = false
	game.ui.show_place(kind)

func cancel_place() -> void:
	placing = ""
	ghost.visible = false
	game.ui.show_place("")

func confirm_place() -> void:
	if placing == "":
		return
	if place_set and game.build(0, placing, place_p):
		cancel_place()
	else:
		game.ui.note("ما يصير تبني هنا: اختار مكان فارغ قرب مقرك أو نقطة تملكها")

func _process(_d: float) -> void:
	if placing != "" and place_set:
		var ok: bool = game.can_place(0, placing, place_p)
		ghost_mat.albedo_color = Color(0.3, 1.0, 0.4, 0.45) if ok else Color(1.0, 0.3, 0.25, 0.45)

func _ground(pos: Vector2):
	var cam: Camera3D = game.cam_rig.cam
	var o := cam.project_ray_origin(pos)
	var n := cam.project_ray_normal(pos)
	if n.y > -0.01:
		return null
	var g := o + n * (-o.y / n.y)
	if absf(g.x) > 62.0 or absf(g.z) > 62.0:
		return null
	return g

func _tap(pos: Vector2) -> void:
	if not game.ready_ok or game.game_over or game.ui.blocks(pos):
		return
	var g = _ground(pos)
	if placing != "":
		if g != null:
			place_p = Vector3(snappedf(g.x, 0.5), 0, snappedf(g.z, 0.5))
			place_set = true
			ghost.position = place_p + Vector3(0, D.BUILD[placing].size.y * 0.5, 0)
			ghost.visible = true
		return
	var cam: Camera3D = game.cam_rig.cam
	var best = null
	var bd := 48.0
	for sq in game.squads:
		if sq.side != 0:
			continue
		for s in sq.members:
			if not s.visible:
				continue
			var wp: Vector3 = s.global_position + Vector3(0, 0.9, 0)
			if cam.is_position_behind(wp):
				continue
			var d := cam.unproject_position(wp).distance_to(pos)
			if d < bd:
				bd = d
				best = sq
	if best != null:
		game.select(best)
		return
	var h = _house_at(pos)
	if h != null:
		if h.sq != null and h.sq.side == 0 and h.sq.house == h:
			game.select(h.sq)
		elif game.selected != null:
			if game.selected.garrison(h):
				game.fx.ping(h.door)
			elif game.selected.def.vehicle:
				game.ui.note("الآليات ما تدخل البنايات")
			else:
				game.ui.note("البناية مشغولة")
		return
	if game.selected != null and g != null:
		game.selected.move_to(g, true)

func _house_at(pos: Vector2):
	var cam: Camera3D = game.cam_rig.cam
	var o := cam.project_ray_origin(pos)
	var q := PhysicsRayQueryParameters3D.create(o, o + cam.project_ray_normal(pos) * 400.0)
	var r: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	return game.house_by_body(r.collider) if not r.is_empty() else null

func _unhandled_input(ev: InputEvent) -> void:
	var cam = game.cam_rig
	if cam == null:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
			if touches.size() == 1:
				tap_start = ev.position
				tap_moved = false
				multi = false
			else:
				multi = true
		else:
			touches.erase(ev.index)
			if touches.is_empty() and not tap_moved and not multi:
				_tap(ev.position)
	elif ev is InputEventScreenDrag:
		if touches.size() >= 2:
			var keys := touches.keys()
			var i0 = keys[0]
			var i1 = keys[1]
			var a0: Vector2 = touches[i0]
			var a1: Vector2 = touches[i1]
			touches[ev.index] = ev.position
			if ev.index == i0 or ev.index == i1:
				var b0: Vector2 = touches[i0]
				var b1: Vector2 = touches[i1]
				var d0 := a0.distance_to(a1)
				if d0 > 1.0:
					cam.zoom(b0.distance_to(b1) / d0)
				cam.turn(wrapf((b1 - b0).angle() - (a1 - a0).angle(), -PI, PI))
				cam.pan(((b0 + b1) - (a0 + a1)) * 0.5)
		else:
			touches[ev.index] = ev.position
			if not tap_moved and ev.position.distance_to(tap_start) > 14.0:
				tap_moved = true
			if tap_moved and not multi:
				cam.pan(ev.relative)
	elif ev is InputEventMouseButton:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					mouse_down = true
					tap_start = ev.position
					tap_moved = false
				else:
					mouse_down = false
					if not tap_moved:
						_tap(ev.position)
			MOUSE_BUTTON_RIGHT:
				rmouse_down = ev.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if ev.pressed:
					cam.zoom(1.12)
			MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					cam.zoom(1.0 / 1.12)
	elif ev is InputEventMouseMotion:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mouse_down:
			if not tap_moved and ev.position.distance_to(tap_start) > 8.0:
				tap_moved = true
			if tap_moved:
				cam.pan(ev.relative)
		elif rmouse_down:
			cam.turn(-ev.relative.x * 0.008)
