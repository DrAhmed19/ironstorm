extends Node3D
## القاعدة الأساسية: خريطة، فرق، نقاط سيطرة، موارد، غطاء، وعدو آلي.

const SoldierScript := preload("res://scripts/soldier.gd")
const CamScript := preload("res://scripts/cam.gd")
const UIScript := preload("res://scripts/ui.gd")
const UpdaterScript := preload("res://scripts/updater.gd")

const TYPES := [
	{"name": "رماة", "cost": 100, "men": 4, "range": 26.0, "acc": 0.6, "dmg": 20.0, "sup": 6.0, "cd": Vector2(0.8, 1.4), "nade": true},
	{"name": "رشاش", "cost": 130, "men": 3, "range": 31.0, "acc": 0.45, "dmg": 11.0, "sup": 8.0, "cd": Vector2(0.25, 0.45), "nade": false},
	{"name": "اقتحام", "cost": 120, "men": 5, "range": 18.0, "acc": 0.75, "dmg": 20.0, "sup": 4.0, "cd": Vector2(0.6, 1.0), "nade": true},
]
const NADE_CD := 25.0
const NADE_RANGE := 18.0
const NADE_R := 4.5
const REINFORCE := 20.0
const COST := 100.0
const StructScript := preload("res://scripts/structure.gd")
const BUILD := {
	"barracks": {"name": "ثكنة", "cost": 150, "hp": 600.0, "size": Vector3(5, 3, 4)},
	"turret": {"name": "رشاش ثابت", "cost": 120, "hp": 300.0, "size": Vector3(1.8, 1.4, 1.8)},
	"sandbag": {"name": "ساتر", "cost": 30, "hp": 150.0, "size": Vector3(4, 0.9, 0.6)},
}
const HQ_HP := 2500.0
const PROD_TIME := 6.0
const MAX_SQUADS := 6
const RANGE := 26.0
const CAP_R := 7.0
const TICKETS := 600.0

var demo := false
var ready_ok := false
var game_over := false
var nav_region: NavigationRegion3D
var nav_map: RID
var cam_rig
var ui
var fx_mesh: ImmediateMesh
var squads: Array = []
var points: Array = []
var cover_spots: Array = []
var mp := [150.0, 150.0]
var tickets := [TICKETS, TICKETS]
var prod := [-1.0, -1.0]
var prod_type := [0, 0]
var hq := [Vector3(-46, 0, 46), Vector3(46, 0, -46)]
var col := [Color(0.25, 0.5, 1.0), Color(0.95, 0.25, 0.2)]
var selected = null
var ai_t := 0.0
var nades: Array = []
var structs: Array = []
var place_mode := ""
var rebake := false
var booms: Array = []
var next_id := 1
var tracers: Array = []
var markers: Array = []
var mats := {}
var touches := {}
var tap_start := Vector2.ZERO
var tap_moved := false
var multi := false
var mouse_down := false
var rmouse_down := false
var demo_t := 0.0

# ---------------------------------------------------------------- setup

func smat(c: Color, unshaded := false) -> StandardMaterial3D:
	var key := c.to_html() + str(unshaded)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats[key] = m
	return m

func _ready() -> void:
	demo = "--demo" in OS.get_cmdline_user_args()
	if demo:
		seed(7)
	else:
		randomize()
	_env()
	_build_map()
	cam_rig = CamScript.new()
	add_child(cam_rig)
	cam_rig.setup(Vector3(-30, 0, 30))
	ui = UIScript.new()
	add_child(ui)
	ui.setup(self)
	var fxi := MeshInstance3D.new()
	fx_mesh = ImmediateMesh.new()
	fxi.mesh = fx_mesh
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.vertex_color_use_as_albedo = true
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fxi.material_override = fm
	fxi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fxi)
	await _bake()
	for s in 2:
		for k in 2:
			_spawn_squad(s, 0 if k == 0 else 1 + s, k)
	if demo:
		selected = squads[0]
	ready_ok = true
	if not demo:
		add_child(UpdaterScript.new())

func _env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.75)
	sm.sky_horizon_color = Color(0.78, 0.76, 0.7)
	sm.ground_horizon_color = Color(0.6, 0.55, 0.45)
	sm.ground_bottom_color = Color(0.35, 0.3, 0.25)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

func _build_map() -> void:
	nav_region = NavigationRegion3D.new()
	add_child(nav_region)
	_block(Vector3(0, -0.5, 0), Vector3(130, 1, 130), Color(0.56, 0.5, 0.36), false)
	for s in 2:
		_make_struct("hq", s, hq[s])
	var pts := [Vector3(-28, 0, -8), Vector3(-12, 0, 30)]
	_make_point(Vector3.ZERO)
	for p in pts:
		_make_point(p)
		_make_point(-p)
	for p in points:
		var c: Vector3 = p.pos
		_wall(c.x, c.z - 4.5, true, 5.0)
		_wall(c.x, c.z + 4.5, true, 5.0)
		_wall(c.x - 4.5, c.z, false, 5.0)
		_wall(c.x + 4.5, c.z, false, 5.0)
	# walls in the open: [x, z, along_x, length] mirrored
	for w in [[-20, 14, true, 6], [-38, 4, false, 6], [-24, 40, true, 6], [-14, -12, false, 6], [-34, -22, true, 5]]:
		_wall(w[0], w[1], w[2], w[3])
		_wall(-w[0], -w[1], w[2], w[3])
	# buildings: [x, z, sx, sy, sz] mirrored
	for b in [[-18, 8, 7, 6, 7], [-36, 18, 6, 5, 9], [8, 18, 6, 6, 6], [-4, 44, 8, 5, 5]]:
		for sgn in [1, -1]:
			_block(Vector3(b[0] * sgn, b[3] * 0.5, b[1] * sgn), Vector3(b[2], b[3], b[4]), Color(0.62, 0.58, 0.5), false)

func _make_struct(kind: String, side: int, p: Vector3) -> void:
	var d: Dictionary = BUILD.get(kind, {"hp": HQ_HP, "size": Vector3(8, 4, 6)})
	var s = StructScript.new()
	s.game = self
	s.kind = kind
	s.side = side
	s.hp = d.hp
	s.max_hp = d.hp
	s.size = d.size
	s.position = Vector3(p.x, 0, p.z)
	add_child(s)
	s.setup_visuals()
	var c: Color = Color(0.7, 0.62, 0.4) if kind == "sandbag" else col[side].darkened(0.35 if kind == "hq" else 0.2)
	var before := cover_spots.size()
	s.body = _block(s.position + Vector3(0, s.size.y * 0.5, 0), s.size, c, kind == "sandbag")
	s.spots = cover_spots.slice(before)
	structs.append(s)

func has_barracks(side: int) -> bool:
	return structs.any(func(s): return s.side == side and s.kind == "barracks")

## البناء قرب المقر أو قرب نقطة تملكها، وبمكان فارغ.
func can_place(side: int, kind: String, p: Vector3) -> bool:
	if mp[side] < BUILD[kind].cost or absf(p.x) > 60.0 or absf(p.z) > 60.0:
		return false
	var near: bool = p.distance_to(hq[side]) < 28.0
	for pt in points:
		if pt.owner == side and p.distance_to(pt.pos) < CAP_R + 4.0:
			near = true
	if not near:
		return false
	var shape := BoxShape3D.new()
	shape.size = BUILD[kind].size + Vector3(0.6, 0, 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), Vector3(p.x, shape.size.y * 0.5 + 0.1, p.z))
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	for sq in squads:
		for s in sq.m:
			if absf(s.position.x - p.x) < shape.size.x * 0.5 and absf(s.position.z - p.z) < shape.size.z * 0.5:
				return false
	return true

func build(side: int, kind: String, p: Vector3) -> bool:
	if not can_place(side, kind, p):
		return false
	mp[side] -= BUILD[kind].cost
	_make_struct(kind, side, p)
	rebake = true
	return true

func on_structure_death(s) -> void:
	structs.erase(s)
	for c in s.spots:
		if c.by != null and is_instance_valid(c.by):
			c.by.cover_idx = -1
		c.by = null
		c.dead = true
	booms.append({"p": s.position, "t": 0.0})
	s.body.get_parent().remove_child(s.body)
	s.body.queue_free()
	s.queue_free()
	rebake = true
	if s.kind == "hq":
		game_over = true
		ui.end(s.side == 1)

func _wall(x: float, z: float, along_x: bool, length: float) -> void:
	var size := Vector3(length, 0.9, 0.5) if along_x else Vector3(0.5, 0.9, length)
	_block(Vector3(x, 0.45, z), size, Color(0.66, 0.6, 0.42), true)

func _block(pos: Vector3, size: Vector3, c: Color, cover: bool) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = smat(c)
	sb.add_child(mi)
	nav_region.add_child(sb)
	if cover:
		var along_x := size.x >= size.z
		var length := size.x if along_x else size.z
		var th := (size.z if along_x else size.x) * 0.5 + 0.6
		var n := int(length / 1.2)
		for i in n:
			var t := -(n - 1) * 0.6 + i * 1.2
			for sgn in [-1.0, 1.0]:
				var nrm := Vector3(0, 0, sgn) if along_x else Vector3(sgn, 0, 0)
				var off := Vector3(t, 0, 0) if along_x else Vector3(0, 0, t)
				cover_spots.append({"pos": Vector3(pos.x, 0, pos.z) + off + nrm * th, "n": nrm, "by": null, "dead": false})
	return sb

func _make_point(p: Vector3) -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = CAP_R
	cm.bottom_radius = CAP_R
	cm.height = 0.04
	disc.mesh = cm
	disc.position = p + Vector3(0, 0.03, 0)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.85, 0.85, 0.85, 0.3)
	disc.material_override = dm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.07
	pm.height = 5.0
	pole.mesh = pm
	pole.position = p + Vector3(0, 2.5, 0)
	pole.material_override = smat(Color(0.3, 0.3, 0.3))
	add_child(pole)
	var flag := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.6, 1.0, 0.05)
	flag.mesh = fbm
	flag.position = p + Vector3(0.8, 4.4, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.85, 0.85)
	flag.material_override = fm
	add_child(flag)
	points.append({"pos": p, "owner": -1, "prog": 0.0, "disc": dm, "flag": fm})

func _bake() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)
	nav_map = get_world_3d().navigation_map
	while NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		await get_tree().physics_frame
	await get_tree().physics_frame
	for c in cover_spots:
		c.pos = NavigationServer3D.map_get_closest_point(nav_map, c.pos)

# ---------------------------------------------------------------- squads

func squad_count(side: int) -> int:
	var n := 0
	for sq in squads:
		if sq.side == side:
			n += 1
	return n

func _spawn_squad(side: int, type := 0, k := 0) -> void:
	var sq := {"id": next_id, "side": side, "m": [], "idle": 0.0, "goal": -1,
		"type": type, "sup": 0.0, "retreat": false, "nade_cd": 0.0, "heal_t": 0.0}
	next_id += 1
	var dir: Vector3 = (Vector3.ZERO - hq[side]).normalized()
	var base: Vector3 = hq[side] + dir * 9.0
	var right := dir.cross(Vector3.UP)
	for i in TYPES[type].men:
		_add_soldier(sq, base + right * ((i - (TYPES[type].men - 1) * 0.5) * 1.3), dir)
	squads.append(sq)
	order_move(sq, base + dir * (7.0 + k * 3.0) + right * (k * 7.0 - 3.5))
	ui.refresh()

func _add_soldier(sq: Dictionary, p: Vector3, dir: Vector3) -> Node3D:
	var s = SoldierScript.new()
	s.setup(self, sq, sq.side, col[sq.side])
	s.position = p
	s.rotation.y = atan2(dir.x, dir.z)
	add_child(s)
	sq.m.append(s)
	return s

func retreat(sq: Dictionary) -> void:
	if sq == null or sq.m.is_empty():
		return
	order_move(sq, hq[sq.side] + (Vector3.ZERO - hq[sq.side]).normalized() * 9.0)
	sq.retreat = true
	sq.goal = -1
	ui.refresh()

func nade_target(sq: Dictionary):
	if not TYPES[sq.type].nade or sq.nade_cd > 0.0 or sq.retreat:
		return null
	var best = null
	var bd := NADE_RANGE
	for s in sq.m:
		for other in squads:
			if other.side == sq.side:
				continue
			for e in other.m:
				var d: float = s.position.distance_to(e.position)
				if d < bd:
					bd = d
					best = [s, e]
	return best

func throw_nade(sq: Dictionary) -> bool:
	if sq == null:
		return false
	var t = nade_target(sq)
	if t == null:
		return false
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	mi.mesh = sm
	mi.material_override = smat(Color(0.1, 0.15, 0.1))
	add_child(mi)
	nades.append({"a": t[0].muzzle(), "b": t[1].position, "t": 0.0, "mi": mi, "side": sq.side})
	sq.nade_cd = NADE_CD
	return true

func _explode(p: Vector3, side: int) -> void:
	booms.append({"p": p, "t": 0.0})
	_blast_structs(p, side)
	for other in squads.duplicate():
		if other.side == side:
			continue
		var caught := false
		for e in other.m.duplicate():
			var d: float = e.position.distance_to(p)
			if d < NADE_R:
				caught = true
				e.damage(120.0 * (1.0 - 0.6 * d / NADE_R) * (0.5 if other.retreat else 1.0))
		if caught:
			other.sup = minf(100.0, other.sup + 45.0)

func _blast_structs(p: Vector3, side: int) -> void:
	for b in structs.duplicate():
		if b.side != side and p.distance_to(b.position) < NADE_R + b.size.x * 0.4:
			b.damage(90.0)

func _squad_states(delta: float) -> void:
	for sq in squads:
		sq.nade_cd = maxf(0.0, sq.nade_cd - delta)
		sq.sup = maxf(0.0, sq.sup - 15.0 * delta)
		var home: bool = not sq.m.is_empty() and sq.m[0].position.distance_to(hq[sq.side]) < 16.0
		if sq.retreat and home and not sq.m.any(func(s): return s.is_moving()):
			sq.retreat = false
			ui.refresh()
		# تعويض الجنود قرب المقر
		if home and not sq.retreat and sq.m.size() < TYPES[sq.type].men and mp[sq.side] >= REINFORCE:
			sq.heal_t += delta
			if sq.heal_t >= 2.0:
				sq.heal_t = 0.0
				mp[sq.side] -= REINFORCE
				var near: Vector3 = sq.m[0].position
				_add_soldier(sq, NavigationServer3D.map_get_closest_point(nav_map, near + Vector3(0.9, 0, 0.9)), -hq[sq.side].normalized())
				ui.refresh()

	for n in nades.duplicate():
		n.t += delta / 1.1
		var p: Vector3 = n.a.lerp(n.b, minf(n.t, 1.0))
		p.y += sin(PI * minf(n.t, 1.0)) * 4.0
		n.mi.position = p
		if n.t >= 1.0:
			nades.erase(n)
			n.mi.queue_free()
			_explode(n.b, n.side)

func request_squad(side: int, type := 0) -> bool:
	if type > 0 and not has_barracks(side):
		return false
	var cost: float = TYPES[type].cost
	if prod[side] >= 0.0 or mp[side] < cost or squad_count(side) >= MAX_SQUADS:
		return false
	mp[side] -= cost
	prod_type[side] = type
	prod[side] = PROD_TIME
	return true

func select(sq) -> void:
	selected = sq
	ui.refresh()

func order_move(sq: Dictionary, dest: Vector3) -> void:
	sq.retreat = false
	dest = NavigationServer3D.map_get_closest_point(nav_map, dest)
	var mem: Array = sq.m.filter(func(s): return not s.dead)
	if mem.is_empty():
		return
	for s in mem:
		s.release_cover()
	var edir: Vector3 = (hq[1 - sq.side] - dest).normalized()
	var cands := []
	for i in cover_spots.size():
		var c = cover_spots[i]
		if not c.dead and c.by == null and c.pos.distance_to(dest) < 6.0:
			var sc: float = c.pos.distance_to(dest) + (8.0 if c.n.dot(edir) > 0.0 else 0.0)
			cands.append([sc, i])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var goals := []
	for i in mem.size():
		if i < cands.size():
			goals.append({"p": cover_spots[cands[i][1]].pos, "c": cands[i][1]})
		else:
			var ang := TAU * i / mem.size() + 0.4
			goals.append({"p": NavigationServer3D.map_get_closest_point(nav_map, dest + Vector3(cos(ang), 0, sin(ang)) * 1.6), "c": -1})
	var free := mem.duplicate()
	for g in goals:
		var best = null
		var bd := 1e9
		for s in free:
			var d: float = s.position.distance_to(g.p)
			if d < bd:
				bd = d
				best = s
		free.erase(best)
		if g.c >= 0:
			cover_spots[g.c].by = best
		best.go(NavigationServer3D.map_get_path(nav_map, best.position, g.p, true), g.c)
	sq.idle = 0.0

# ---------------------------------------------------------------- combat

func los(a: Vector3, b: Vector3, skip: Array[RID] = []) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.4, 0), b + Vector3(0, 1.4, 0))
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func find_target(s):
	var cands := []
	for sq in squads:
		if sq.side == s.side:
			continue
		for e in sq.m:
			var d: float = s.position.distance_to(e.position)
			if d < TYPES[s.sq.type].range:
				cands.append([d, e])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(3, cands.size()):
		var mine: Array[RID] = []
		if s is StructScript:
			mine.append(s.body.get_rid())
		if los(s.position, cands[i][1].position, mine):
			return cands[i][1]
	# لا يوجد جنود: اضرب المباني
	if s is StructScript:
		return null
	for b in structs:
		if b.side != s.side and s.position.distance_to(b.position) < TYPES[s.sq.type].range:
			var skip: Array[RID] = [b.body.get_rid()]
			if los(s.position, b.position, skip):
				return b
	return null

func shoot(a, t) -> void:
	var d: float = a.position.distance_to(t.position)
	var w: Dictionary = TYPES[a.sq.type]
	var acc: float = w.acc - d / 70.0
	if a.pinned():
		acc *= 0.5
	if a.is_moving():
		acc *= 0.5
	if t.protected_from(a.position):
		acc *= 0.35
	var hit := randf() < acc
	t.sq.sup = minf(100.0, t.sq.sup + w.sup * (0.4 if t.protected_from(a.position) else 1.0))
	var to: Vector3 = t.position + Vector3(0, 1.1, 0)
	if not hit:
		to += Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.8), randf_range(-1.2, 1.2))
	tracers.append({"a": a.muzzle(), "b": to, "t": 0.0})
	a.flash()
	if hit:
		t.damage(w.dmg * (0.5 if t.sq.retreat else 1.0))

func on_death(s) -> void:
	tickets[s.side] -= 4.0
	var sq: Dictionary = s.sq
	sq.m.erase(s)
	if sq.m.is_empty():
		squads.erase(sq)
		if selected == sq:
			selected = null
	ui.refresh()

# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if not ready_ok or game_over:
		return
	for sq in squads.duplicate():
		var moving := false
		for s in sq.m.duplicate():
			s.tick(delta)
			if is_instance_valid(s) and not s.dead and s.is_moving():
				moving = true
		sq.idle = 0.0 if moving else sq.idle + delta
	for s in structs:
		s.tick(delta)
	if rebake:
		rebake = false
		nav_region.bake_navigation_mesh(false)
	_squad_states(delta)
	_points(delta)
	_economy(delta)
	ai_t -= delta
	if ai_t <= 0.0:
		ai_t = 1.0
		_ai(1)
		if demo:
			_ai(0)

func _points(delta: float) -> void:
	for p in points:
		var c := [0, 0]
		for sq in squads:
			for s in sq.m:
				if s.position.distance_to(p.pos) < CAP_R:
					c[sq.side] += 1
		var rate := 0.0
		if c[0] > 0 and c[1] == 0:
			rate = 0.06 + 0.02 * mini(c[0], 4)
		elif c[1] > 0 and c[0] == 0:
			rate = -(0.06 + 0.02 * mini(c[1], 4))
		p.prog = clampf(p.prog + rate * delta, -1.0, 1.0)
		if p.prog >= 1.0:
			p.owner = 0
		elif p.prog <= -1.0:
			p.owner = 1
		elif p.owner == 0 and p.prog <= 0.0:
			p.owner = -1
		elif p.owner == 1 and p.prog >= 0.0:
			p.owner = -1
		elif p.owner == -1 and rate == 0.0:
			p.prog = move_toward(p.prog, 0.0, 0.05 * delta)
		var base := Color(0.85, 0.85, 0.85)
		var cc: Color = base.lerp(col[0], p.prog) if p.prog > 0.0 else base.lerp(col[1], -p.prog)
		p.disc.albedo_color = Color(cc.r, cc.g, cc.b, 0.32)
		p.flag.albedo_color = base if p.owner < 0 else col[p.owner]

func owned(side: int) -> int:
	var n := 0
	for p in points:
		if p.owner == side:
			n += 1
	return n

func _economy(delta: float) -> void:
	var own := [owned(0), owned(1)]
	for s in 2:
		mp[s] += (1.0 + 1.6 * own[s]) * delta
		if prod[s] >= 0.0:
			prod[s] -= delta
			if prod[s] < 0.0:
				_spawn_squad(s, prod_type[s])
	var diff: int = own[0] - own[1]
	if diff > 0:
		tickets[1] -= diff * 0.8 * delta
	elif diff < 0:
		tickets[0] -= -diff * 0.8 * delta
	if tickets[0] <= 0.0 or tickets[1] <= 0.0:
		game_over = true
		ui.end(tickets[1] <= 0.0)

func _ai(side: int) -> void:
	var saving := not has_barracks(side) and squad_count(side) >= 2
	if not saving and prod[side] < 0.0 and squad_count(side) < MAX_SQUADS:
		var want := (next_id + side) % 3 if has_barracks(side) else 0
		request_squad(side, want)
	for sq in squads:
		if sq.side != side or sq.retreat:
			continue
		if sq.m.size() == 1:
			retreat(sq)
		elif randf() < 0.35:
			throw_nade(sq)
	if not has_barracks(side) or randf() < 0.03:
		var kind := "turret" if has_barracks(side) else "barracks"
		if mp[side] >= BUILD[kind].cost:
			var mid: Vector3 = hq[side] + (Vector3.ZERO - hq[side]).normalized() * 12.0
			build(side, kind, mid + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)))
	if squad_count(side) >= 4:
		for sq in squads:
			if sq.side == side and not sq.retreat and sq.id % 3 == 0 and sq.idle > 1.5:
				sq.goal = -1
				order_move(sq, hq[1 - side] + (Vector3.ZERO - hq[1 - side]).normalized() * 11.0)
	var taken := {}
	for sq in squads:
		if sq.side == side and sq.goal >= 0:
			taken[sq.goal] = taken.get(sq.goal, 0) + 1
	for sq in squads:
		if sq.side != side or sq.retreat or sq.idle < 1.5 or sq.m.is_empty() or (squad_count(side) >= 4 and sq.id % 3 == 0):
			continue
		var cur: int = sq.goal
		if cur >= 0 and points[cur].owner != side:
			continue
		var center: Vector3 = sq.m[0].position
		var best := -1
		var bs := 1e9
		for i in points.size():
			var p = points[i]
			var full: bool = p.owner == side and absf(p.prog) >= 1.0
			var sc: float = center.distance_to(p.pos) + taken.get(i, 0) * 30.0 + (60.0 if full else 0.0)
			if sc < bs:
				bs = sc
				best = i
		if best >= 0 and best != cur:
			if cur >= 0:
				taken[cur] -= 1
			taken[best] = taken.get(best, 0) + 1
			sq.goal = best
			order_move(sq, points[best].pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))

# ---------------------------------------------------------------- fx + demo camera

func _process(delta: float) -> void:
	if demo and ready_ok:
		_demo_cam(delta)
	fx_mesh.clear_surfaces()
	if cam_rig == null:
		return
	var cpos: Vector3 = cam_rig.cam.global_position
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for tr in tracers.duplicate():
		tr.t += delta / 0.12
		if tr.t > 1.35:
			tracers.erase(tr)
			continue
		var h: Vector3 = tr.a.lerp(tr.b, minf(tr.t, 1.0))
		var tl: Vector3 = tr.a.lerp(tr.b, clampf(tr.t - 0.35, 0.0, 1.0))
		var sd := (h - tl).cross(cpos - h).normalized() * 0.05
		_quad(verts, cols, tl - sd, tl + sd, h + sd, h - sd, Color(1.0, 0.85, 0.4, 0.95))
	for mk in markers.duplicate():
		mk.t += delta / 0.8
		if mk.t > 1.0:
			markers.erase(mk)
			continue
		var r0: float = 0.6 + mk.t * 1.4
		var r1: float = r0 + 0.18
		var c: Color = Color(1.0, 1.0, 1.0, 1.0 - mk.t)
		for i in 20:
			var a0 := TAU * i / 20.0
			var a1 := TAU * (i + 1) / 20.0
			var p: Vector3 = mk.p + Vector3(0, 0.08, 0)
			_quad(verts, cols, p + Vector3(cos(a0), 0, sin(a0)) * r0, p + Vector3(cos(a0), 0, sin(a0)) * r1,
				p + Vector3(cos(a1), 0, sin(a1)) * r1, p + Vector3(cos(a1), 0, sin(a1)) * r0, c)
	for bm in booms.duplicate():
		bm.t += delta / 0.5
		if bm.t > 1.0:
			booms.erase(bm)
			continue
		var br: float = NADE_R * sqrt(bm.t)
		var bc := Color(1.0, 0.6 - 0.35 * bm.t, 0.1, 0.85 * (1.0 - bm.t))
		for i in 24:
			var a0 := TAU * i / 24.0
			var a1 := TAU * (i + 1) / 24.0
			var o: Vector3 = bm.p + Vector3(0, 0.15, 0)
			var top: Vector3 = o + Vector3(0, 2.2 * (1.0 - bm.t), 0)
			_quad(verts, cols, top, o + Vector3(cos(a0), 0, sin(a0)) * br, o + Vector3(cos(a1), 0, sin(a1)) * br, top, bc)
	if verts.is_empty():
		return
	fx_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		fx_mesh.surface_set_color(cols[i])
		fx_mesh.surface_add_vertex(verts[i])
	fx_mesh.surface_end()

func _quad(v: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3, e: Vector3, col_: Color) -> void:
	for p in [a, b, d, a, d, e]:
		v.append(p)
		c.append(col_)

func _demo_cam(delta: float) -> void:
	demo_t += delta
	var sum := Vector3.ZERO
	var n := 0
	for sq in squads:
		if sq.side == 0:
			for s in sq.m:
				sum += s.position
				n += 1
	if n > 0:
		cam_rig.t_pos = cam_rig.t_pos.lerp(sum / n, minf(1.0, 0.8 * delta))
	cam_rig.t_yaw += 0.04 * delta
	cam_rig.t_dist = 34.0 + 10.0 * sin(demo_t * 0.25)

# ---------------------------------------------------------------- input

func _unhandled_input(ev: InputEvent) -> void:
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
					cam_rig.zoom(b0.distance_to(b1) / d0)
				cam_rig.turn(wrapf((b1 - b0).angle() - (a1 - a0).angle(), -PI, PI))
				cam_rig.pan(((b0 + b1) - (a0 + a1)) * 0.5)
		else:
			touches[ev.index] = ev.position
			if not tap_moved and ev.position.distance_to(tap_start) > 14.0:
				tap_moved = true
			if tap_moved and not multi:
				cam_rig.pan(ev.relative)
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
					cam_rig.zoom(1.12)
			MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					cam_rig.zoom(1.0 / 1.12)
	elif ev is InputEventMouseMotion:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mouse_down:
			if not tap_moved and ev.position.distance_to(tap_start) > 8.0:
				tap_moved = true
			if tap_moved:
				cam_rig.pan(ev.relative)
		elif rmouse_down:
			cam_rig.turn(-ev.relative.x * 0.008)

func _tap(pos: Vector2) -> void:
	if not ready_ok or game_over or ui.blocks(pos):
		return
	var cam: Camera3D = cam_rig.cam
	if place_mode != "":
		var ro := cam.project_ray_origin(pos)
		var rn := cam.project_ray_normal(pos)
		if rn.y < -0.01 and build(0, place_mode, ro + rn * (-ro.y / rn.y)):
			place_mode = ""
		else:
			ui.note("ما يصير تبني هنا. اختار مكان فارغ قرب مقرك أو نقطة تملكها")
		return
	var best = null
	var bd := 48.0
	for sq in squads:
		if sq.side != 0:
			continue
		for s in sq.m:
			var wp: Vector3 = s.global_position + Vector3(0, 0.9, 0)
			if cam.is_position_behind(wp):
				continue
			var d := cam.unproject_position(wp).distance_to(pos)
			if d < bd:
				bd = d
				best = sq
	if best != null:
		select(best)
		return
	if selected == null:
		return
	var o := cam.project_ray_origin(pos)
	var n := cam.project_ray_normal(pos)
	if n.y > -0.01:
		return
	var g := o + n * (-o.y / n.y)
	if absf(g.x) > 62.0 or absf(g.z) > 62.0:
		return
	order_move(selected, g)
	markers.append({"p": NavigationServer3D.map_get_closest_point(nav_map, g), "t": 0.0})

func focus(sq) -> void:
	if sq.m.is_empty():
		return
	var sum := Vector3.ZERO
	for s in sq.m:
		sum += s.position
	cam_rig.t_pos = sum / sq.m.size()
