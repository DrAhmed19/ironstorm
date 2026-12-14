extends Node3D
## المعركة: تربط الخريطة، الفرق، المباني، الاقتصاد، الضباب، الخصم الآلي، والواجهة.

const D := preload("res://scripts/defs.gd")
const SquadScript := preload("res://scripts/squad.gd")
const SoldierScript := preload("res://scripts/soldier.gd")
const StructScript := preload("res://scripts/structure.gd")
const MapScript := preload("res://scripts/map.gd")
const CamScript := preload("res://scripts/cam.gd")
const UIScript := preload("res://scripts/ui.gd")
const InputScript := preload("res://scripts/input.gd")
const AIScript := preload("res://scripts/ai.gd")
const FXScript := preload("res://scripts/fx.gd")
const BaijiScript := preload("res://scripts/baiji.gd")
const Scenery := preload("res://scripts/scenery.gd")
const Assets := preload("res://scripts/assets.gd")

var demo := false
## معركة التجربة: فرق قريبة من بعض، بدون ضباب ولا نهاية، والعدو يرجع كل ما ينتهي
var test := false
var test_t := 0.0
## مهمة القصة إذا موجودة، وإلا معركة سريعة
var mission = null
var ready_ok := false
var game_over := false
var nav_region: NavigationRegion3D
var nav_map: RID
var cam_rig
var ui
var fx
var player
var ais: Array = []
var squads: Array = []
var structs: Array = []
var points: Array = []
var cover_spots: Array = []
var houses: Array = []
## جدران وأسيجة وبنايات تنهدم بالانفجارات
var props: Array = []
var mp := [200.0, 200.0]
var mun := [40.0, 40.0]
var tickets := [D.TICKETS, D.TICKETS]
var prod := [-1.0, -1.0]
var prod_type := [0, 0]
var hq_pos := [Vector3(-46, 0, 46), Vector3(46, 0, -46)]
var col := [Color(0.25, 0.5, 1.0), Color(0.95, 0.25, 0.2)]
var selected = null
var next_id := 1
var rebake := false
var baking := false
var fog_t := 0.0
var demo_t := 0.0
var mats := {}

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

# ---------------------------------------------------------------- setup

func _ready() -> void:
	demo = "--demo" in OS.get_cmdline_user_args()
	test = D.mode == "test" and not demo
	_cover()
	if demo:
		seed(7)
	else:
		randomize()
	_env()
	nav_region = NavigationRegion3D.new()
	add_child(nav_region)
	if D.mode == "baiji" and not demo:
		mission = BaijiScript.new(self)
		# الفرقة الذهبية ضد داعش
		col = [Color(0.86, 0.68, 0.22), Color(0.24, 0.23, 0.22)]
		mission.build_map()
	else:
		MapScript.build(self)
	cam_rig = CamScript.new()
	add_child(cam_rig)
	cam_rig.setup(hq_pos[0] + Vector3(12, 0, -12))
	fx = FXScript.new()
	add_child(fx)
	fx.setup(self)
	ui = UIScript.new()
	add_child(ui)
	ui.setup(self)
	player = InputScript.new()
	add_child(player)
	player.setup(self)
	if "--shots" in OS.get_cmdline_user_args():
		var sh = load("res://scripts/shots.gd").new()
		sh.game = self
		add_child(sh)
	await _bake()
	dress_map(Color(0.6, 0.53, 0.38))
	if mission != null:
		ais.append(AIScript.new(self, 1, true))
		mission.start()
		_finish()
		return
	if test:
		_test_setup()
		_finish()
		return
	for s in 2:
		spawn_squad(s, 0)
		spawn_squad(s, 0)
	ais.append(AIScript.new(self, 1))
	if demo:
		ais.append(AIScript.new(self, 0))
	_finish()

## شاشة تحميل تغطي الخريطة لحد ما تجهز الأرض والجنود (بدونها تبين البيوت بدون أرض وتعلّق)
var _cover_layer: CanvasLayer

func _cover() -> void:
	_cover_layer = CanvasLayer.new()
	_cover_layer.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.07, 0.06)
	bg.theme = UIScript.make_theme()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_cover_layer.add_child(bg)
	var l := Label.new()
	l.text = "جاري تجهيز المعركة…"
	l.add_theme_font_size_override("font_size", 34)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bg.add_child(l)
	add_child(_cover_layer)

func _finish() -> void:
	ready_ok = true
	# كم صورة ورا الكواليس حتى تتجهز الشيدرات ومجسمات الجنود، بعدين نشيل الغطاء
	for i in 4:
		await get_tree().process_frame
	if _cover_layer != null:
		var bg: ColorRect = _cover_layer.get_child(0)
		var tw := create_tween()
		tw.tween_property(bg, "modulate:a", 0.0, 0.35)
		tw.tween_callback(_cover_layer.queue_free)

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
	# سماء حقيقية (Poly Haven) إذا موجودة
	var real_sky = Assets.sky_material()
	sky.sky_material = real_sky if real_sky != null else sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# غبرة خفيفة بالجو مثل صيف العراق
	e.fog_enabled = true
	e.fog_light_color = Color(0.78, 0.72, 0.6)
	e.fog_density = 0.0035
	e.fog_sky_affect = 0.3
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

## صندوق صلب يدخل بخريطة الحركة. cover = "heavy" أو "light" يضيف أماكن غطاء على جانبيه.
func block(pos: Vector3, size: Vector3, c: Color, cover: String) -> StaticBody3D:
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
	if cover != "":
		var along_x := size.x >= size.z
		var length := size.x if along_x else size.z
		var th := (size.z if along_x else size.x) * 0.5 + 0.6
		var n := int(length / 1.2)
		for i in n:
			var t := -(n - 1) * 0.6 + i * 1.2
			for sgn in [-1.0, 1.0]:
				var nrm := Vector3(0, 0, sgn) if along_x else Vector3(sgn, 0, 0)
				var off := Vector3(t, 0, 0) if along_x else Vector3(0, 0, t)
				cover_spots.append({"pos": Vector3(pos.x, 0, pos.z) + off + nrm * th, "n": nrm, "by": null, "dead": false, "kind": cover})
	return sb

## خزان مصفى: تصادم صندوق، وشكل أسطوانة.
func make_tank(p: Vector3, size: Vector3) -> void:
	var body := block(p + Vector3(0, size.y * 0.5, 0), size, Color.WHITE, "")
	var mi: MeshInstance3D = body.get_child(1)
	mi.mesh = Scenery.tank_mesh(size)
	mi.material_override = null

## بعد ما تنبني الخريطة: أرض رملية ونخيل بالأماكن الفارغة.
func dress_map(ground: Color) -> void:
	var gmi: MeshInstance3D = nav_region.get_child(0).get_child(1)
	var real_ground = Assets.ground_material()
	gmi.material_override = real_ground if real_ground != null else Scenery.ground_material(ground)
	var space := get_world_3d().direct_space_state
	Scenery.palms(self, 34, func(p: Vector3) -> bool:
		for pt in points:
			if p.distance_to(pt.pos) < D.CAP_R + 3.0:
				return true
		for s in hq_pos:
			if p.distance_to(s) < 16.0:
				return true
		var q := PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 2.5
		q.shape = sh
		q.transform = Transform3D(Basis(), p + Vector3(0, 2.6, 0))
		return not space.intersect_shape(q, 1).is_empty())

func make_point(p: Vector3) -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = D.CAP_R
	cm.bottom_radius = D.CAP_R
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

## بناية يگدر يدخلها فريق واحد ويرمي من شبابيكها.
func make_house(p: Vector3, size: Vector3) -> void:
	var body := block(p + Vector3(0, size.y * 0.5, 0), size, MapScript.HOUSE, "")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	var mi: MeshInstance3D = body.get_child(1)
	mi.mesh = Scenery.house_mesh(size, absi(int(p.x * 7.0 + p.z * 3.0)) % Scenery.WALLS.size())
	mi.material_override = mat
	var h := {"pos": Vector3(p.x, 0, p.z), "size": size, "body": body, "mat": mat, "sq": null, "door": Vector3.ZERO, "seen": false}
	houses.append(h)
	props.append({"body": body, "pos": h.pos, "size": size, "hp": D.PROP_HP.house, "spots": [], "house": h})

## جدار أو سياج: غطاء ينهدم.
func wall(pos: Vector3, size: Vector3, c: Color, kind: String) -> void:
	var before := cover_spots.size()
	var body := block(pos, size, c, kind)
	props.append({"body": body, "pos": Vector3(pos.x, 0, pos.z), "size": size, "hp": D.PROP_HP[kind], "spots": cover_spots.slice(before), "house": null})

## الانفجار يضرب كل جدار أو بناية قريبة (المسافة لأقرب نقطة من حافتها).
func blast_props(p: Vector3, r: float, dmg: float) -> void:
	for pr in props.duplicate():
		var hs: Vector3 = pr.size * 0.5
		var lx := absf(p.x - pr.pos.x) - hs.x
		var lz := absf(p.z - pr.pos.z) - hs.z
		if Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length() < r:
			pr.hp -= dmg
			if pr.hp <= 0.0:
				_destroy_prop(pr)

func _destroy_prop(pr: Dictionary) -> void:
	props.erase(pr)
	for c in pr.spots:
		if c.by != null and is_instance_valid(c.by):
			c.by.cover = null
		c.by = null
		c.dead = true
	pr.body.get_parent().remove_child(pr.body)
	pr.body.queue_free()
	fx.boom(pr.pos + Vector3(0, 0.5, 0), maxf(pr.size.x, pr.size.z) * 0.5 + 1.0)
	var h = pr.house
	if h != null:
		houses.erase(h)
		var sq = h.sq
		if sq != null and sq.house == h:
			# المتحصنين ينصابون ويطلعون من الأنقاض
			for m in sq.members.duplicate():
				m.damage(60.0, true)
			if sq.alive():
				sq.exit_house()
		elif sq != null and sq.house_goal == h:
			sq.house_goal = null
		h.sq = null
		# الأنقاض تبقى غطاء خفيف
		block(Vector3(h.pos.x, 0.25, h.pos.z), Vector3(h.size.x * 0.85, 0.5, h.size.z * 0.85), Color(0.45, 0.42, 0.38), "light")
	rebake = true

func house_by_body(b):
	for h in houses:
		if h.body == b:
			return h
	return null

func free_house_near(p: Vector3, r: float):
	for h in houses:
		if h.sq == null and h.pos.distance_to(p) < r:
			return h
	return null

func tint_house(h) -> void:
	var c := Color(1, 1, 1)
	var sq = h.sq
	if sq != null and sq.house == h and (sq.side == 0 or demo or h.seen):
		c = c.lerp(col[sq.side], 0.45)
	h.mat.albedo_color = c

func make_struct(kind: String, side: int, p: Vector3):
	var d: Dictionary = D.HQ if kind == "hq" else D.BUILD[kind]
	var s = StructScript.new()
	s.setup(self, kind, side, d)
	s.position = Vector3(p.x, 0, p.z)
	add_child(s)
	var c: Color = Color(0.7, 0.62, 0.4) if kind == "sandbag" else col[side].darkened(0.35 if kind == "hq" else 0.15)
	var before := cover_spots.size()
	s.body = block(s.position + Vector3(0, d.size.y * 0.5, 0), d.size, c, "heavy" if kind == "sandbag" else "")
	s.spots = cover_spots.slice(before)
	s.make_visuals()
	structs.append(s)
	return s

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
	nav_region.bake_finished.connect(func(): baking = false)
	while NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		await get_tree().physics_frame
	await get_tree().physics_frame
	for c in cover_spots:
		c.pos = snap(c.pos)
	# الباب: أقرب نقطة مشي قدام البناية من جهة نص الخريطة
	for h in houses:
		var dir: Vector3 = (Vector3.ZERO - h.pos).normalized()
		var d := snap(h.pos + dir * (maxf(h.size.x, h.size.z) * 0.5 + 1.2))
		h.door = Vector3(d.x, 0, d.z)

func snap(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(nav_map, p)

func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(nav_map, a, b, true)

func rally(side: int) -> Vector3:
	return hq_pos[side] + (Vector3.ZERO - hq_pos[side]).normalized() * 12.0

# ---------------------------------------------------------------- squads + buildings

func squad_count(side: int) -> int:
	return squads.filter(func(sq): return sq.side == side).size()

func has_struct(side: int, kind: String) -> bool:
	return count_struct(side, kind) > 0

func count_struct(side: int, kind: String) -> int:
	return structs.filter(func(s): return s.side == side and s.kind == kind).size()

func spawn_squad(side: int, type: int):
	var sq = SquadScript.new(self, next_id, side, type)
	next_id += 1
	var dir: Vector3 = (Vector3.ZERO - hq_pos[side]).normalized()
	var base: Vector3 = hq_pos[side] + dir * 9.0
	var right := dir.cross(Vector3.UP)
	var n: int = sq.roles.size() if sq.roles.size() > 0 else sq.def.men
	for i in n:
		add_soldier(sq, base + right * ((i - (n - 1) * 0.5) * 1.2))
	squads.append(sq)
	var k := squad_count(side) - 1
	sq.move_to(rally(side) + right * float(k % 3 - 1) * 6.0)
	ui.refresh()
	return sq

func add_soldier(sq, p: Vector3):
	var s = SoldierScript.new()
	s.setup(self, sq)
	s.position = p
	var dir: Vector3 = (Vector3.ZERO - hq_pos[sq.side]).normalized()
	s.rotation.y = atan2(dir.x, dir.z)
	s.visible = sq.side == 0 or demo or test
	add_child(s)
	sq.members.append(s)
	return s

func can_request(side: int, type: int) -> bool:
	var d: Dictionary = D.SQUADS[type]
	if prod[side] >= 0.0 or mp[side] < d.cost or mun[side] < d.mun or squad_count(side) >= D.MAX_SQUADS:
		return false
	return d.needs == "" or has_struct(side, d.needs)

func request_squad(side: int, type: int) -> bool:
	if not can_request(side, type):
		return false
	mp[side] -= D.SQUADS[type].cost
	mun[side] -= D.SQUADS[type].mun
	prod[side] = D.PROD_TIME
	prod_type[side] = type
	return true

## البناء قرب المقر أو قرب نقطة تملكها، وبمكان فارغ.
func can_place(side: int, kind: String, p: Vector3) -> bool:
	var d: Dictionary = D.BUILD[kind]
	if mp[side] < d.mp or mun[side] < d.mun or absf(p.x) > 60.0 or absf(p.z) > 60.0:
		return false
	if d.has("needs") and not has_struct(side, d.needs):
		return false
	var near: bool = p.distance_to(hq_pos[side]) < 28.0
	for pt in points:
		if pt.owner == side and p.distance_to(pt.pos) < D.CAP_R + 5.0:
			near = true
	if not near:
		return false
	var shape := BoxShape3D.new()
	shape.size = d.size + Vector3(0.6, 0, 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), Vector3(p.x, shape.size.y * 0.5 + 0.1, p.z))
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	for sq in squads:
		for s in sq.members:
			if absf(s.position.x - p.x) < shape.size.x * 0.5 and absf(s.position.z - p.z) < shape.size.z * 0.5:
				return false
	return true

func build(side: int, kind: String, p: Vector3) -> bool:
	if not can_place(side, kind, p):
		return false
	mp[side] -= D.BUILD[kind].mp
	mun[side] -= D.BUILD[kind].mun
	make_struct(kind, side, p)
	rebake = true
	return true

func on_structure_death(s) -> void:
	structs.erase(s)
	for c in s.spots:
		if c.by != null and is_instance_valid(c.by):
			c.by.cover = null
		c.by = null
		c.dead = true
	fx.boom(s.position)
	s.body.get_parent().remove_child(s.body)
	s.body.queue_free()
	s.queue_free()
	rebake = true
	if s.kind == "hq":
		end_game(1 - s.side)

func select(sq) -> void:
	selected = sq
	ui.refresh()

func focus(sq) -> void:
	if sq.alive():
		cam_rig.t_pos = sq.center()

# ---------------------------------------------------------------- combat

func los(a: Vector3, b: Vector3, skip: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.4, 0), b + Vector3(0, 1.4, 0))
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## أقرب جندي عدو بالمدى ونشوفه، وإذا ماكو جنود فأقرب مبنى.
func armored(t) -> bool:
	return t is StructScript or t.vehicle

func find_target(sh):
	var mine0: Array[RID] = sh.own_rids()
	var at = sh.at_weapon()
	if at != null:
		# الآر بي جي يدوّر على الآليات والمباني أول
		var arm := []
		for sq in squads:
			if sq.side != sh.side and sq.def.vehicle:
				for e in sq.members:
					var d: float = sh.position.distance_to(e.position)
					if d < at.reach:
						arm.append([d, e])
		# الدبابة تفضّل الجنود على المباني، فالمباني بس للآر بي جي هنا
		for b in ([] if at.get("vs_inf", false) else structs):
			if b.side != sh.side and b.kind != "sandbag":
				var d: float = sh.position.distance_to(b.position) - b.radius()
				if d < at.reach:
					arm.append([d, b])
		arm.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(3, arm.size()):
			var sk: Array[RID] = mine0.duplicate()
			sk.append_array(arm[i][1].own_rids())
			if los(sh.position, arm[i][1].position, sk):
				return arm[i][1]
	var r: float = sh.reach()
	var cands := []
	for sq in squads:
		if sq.side == sh.side:
			continue
		for e in sq.members:
			var d: float = sh.position.distance_to(e.position)
			if d < r:
				cands.append([d, e])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var mine: Array[RID] = sh.own_rids()
	for i in mini(3, cands.size()):
		var sk: Array[RID] = mine.duplicate()
		sk.append_array(cands[i][1].own_rids())
		if los(sh.position, cands[i][1].position, sk):
			return cands[i][1]
	if sh is StructScript:
		return null
	for b in structs:
		if b.side != sh.side and sh.position.distance_to(b.position) < r + b.radius():
			var sk: Array[RID] = mine.duplicate()
			sk.append_array(b.own_rids())
			if los(sh.position, b.position, sk):
				return b
	return null

func shoot(a, t) -> void:
	var w: Dictionary = a.weapon()
	var d: float = a.position.distance_to(t.position)
	var cm: float = t.cover_mult(a.position)
	var acc: float = (w.acc - d / 80.0) * a.acc_mult() * cm
	var hit := randf() < acc
	t.suppress(w.sup * (0.5 if cm < 1.0 else 1.0))
	var to: Vector3 = t.aim_point()
	if not hit:
		to += Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.8), randf_range(-1.2, 1.2))
	fx.tracer(a.muzzle(), to)
	a.flash()
	if a.visible:
		var auto: bool = w.id == "mg" or w.vehicle
		fx.sound("mg" if auto else "rifle", a.position, -5.0 if auto else -6.0)
	if hit:
		t.last_from = a.position
		t.damage(w.dmg)

func fire_rocket(a, t, at: Dictionary) -> void:
	var d: float = a.position.distance_to(t.position)
	var hit := randf() < clampf((at.acc - d / 90.0) * a.acc_mult(), 0.1, 0.95)
	var to: Vector3 = t.aim_point()
	if not hit:
		to = t.position + Vector3(randf_range(-2.5, 2.5), 0.2, randf_range(-2.5, 2.5))
	a.flash()
	fx.sound("cannon" if a.vehicle else "rpg", a.position, 0.0 if a.vehicle else -3.0)
	var proj: Node3D = a.rocket_proj() if a.has_method("rocket_proj") else null
	if proj != null:
		# اللهب ورا القاذف (backblast)
		fx.boom(a.backblast(), 1.3)
	fx.rocket(a.muzzle(), to, _rocket_hit.bind(t, to, hit, at, a.side), proj)

func _rocket_hit(t, p: Vector3, hit: bool, at: Dictionary, side: int) -> void:
	var r: float = at.get("splash", 2.0)
	fx.boom(p, r + 0.4)
	blast_props(p, r, at.dmg * 0.6)
	if hit and is_instance_valid(t) and not t.dead:
		t.damage(at.dmg, true, true)
	for sq in squads.duplicate():
		if sq.side == side or sq.def.vehicle:
			continue
		var caught := false
		for e in sq.members.duplicate():
			if e != t and e.position.distance_to(p) < r:
				caught = true
				e.damage(at.get("splash_dmg", 45.0), true)
		if caught:
			sq.add_sup(30.0)

func explode(p: Vector3, side: int) -> void:
	fx.boom(p)
	var r: float = D.NADE.radius
	blast_props(p, r * 0.6, D.NADE.dmg)
	for sq in squads.duplicate():
		if sq.side == side:
			continue
		var hit := false
		for e in sq.members.duplicate():
			var d: float = e.position.distance_to(p)
			if d < r:
				hit = true
				e.damage(D.NADE.dmg * (1.0 - 0.6 * d / r) * (1.3 if e.house != null else 1.0), true)
		if hit:
			sq.add_sup(50.0)
	for b in structs.duplicate():
		if b.side != side and p.distance_to(b.position) < r + b.radius():
			b.damage(D.NADE.dmg, true)

func on_death(s) -> void:
	tickets[s.side] -= 2.0
	var sq = s.sq
	sq.members.erase(s)
	if not sq.alive():
		for h in [sq.house, sq.house_goal]:
			if h != null and h.sq == sq:
				h.sq = null
				tint_house(h)
		squads.erase(sq)
		if selected == sq:
			selected = null
	ui.refresh()

func end_game(winner: int, why := "") -> void:
	if game_over or test:
		return
	game_over = true
	ui.end(winner == 0, why)

# ---------------------------------------------------------------- معركة التجربة

## فرق التجربة: [نوع، مكان، سكن] — كل فرقة مختلطة بكل الأسلحة (TEST_ROLES). توزيع الأسلحة لكل قوة لاحقاً
const TEST_ROLES := ["rifle", "mg", "rpg", "assault", "sniper"]
const TEST_MINE := [[0, Vector3(-6, 0, -8), "golden"], [0, Vector3(-6, 0, -2), "swat"], [0, Vector3(-6, 0, 4), "police"],
	[0, Vector3(-9, 0, -5), "pmf"], [0, Vector3(-9, 0, 1), "army"], [0, Vector3(-9, 0, 7), "erd"],
	[0, Vector3(-12, 0, -8), "commando"], [0, Vector3(-12, 0, -2), "peshmerga"], [0, Vector3(-12, 0, 4), "border"]]
const TEST_FOE := [[0, Vector3(7, 0, 6), ""], [0, Vector3(11, 0, 1), ""], [4, Vector3(14, 0, 9), ""]]

func _test_setup() -> void:
	mp = [2000.0, 0.0]
	mun = [500.0, 0.0]
	cam_rig.min_d = 5.0
	cam_rig.t_pos = Vector3(-8, 0, -2)
	cam_rig.position = cam_rig.t_pos
	cam_rig.t_dist = 18.0
	for t in TEST_MINE:
		spawn_at(0, t[0], t[1] - Vector3(6, 0, 0), t[1], t[2])
	for t in TEST_FOE:
		spawn_at(1, t[0], t[1] + Vector3(3, 0, 3), t[1])
	ais.append(AIScript.new(self, 1, true))

## كل 4 ثواني: إذا فرقة انتهت، ترجع مكانها
func _test_tick(delta: float) -> void:
	test_t -= delta
	if test_t > 0.0:
		return
	test_t = 4.0
	tickets = [D.TICKETS, D.TICKETS]
	for side in 2:
		var list: Array = TEST_MINE if side == 0 else TEST_FOE
		for t in list:
			if not squads.any(func(q): return q.side == side and q.type == t[0] and q.skin == t[2]):
				var far: Vector3 = t[1] * (1.6 if side == 1 else 1.3)
				spawn_at(side, t[0], far, t[1], t[2])

func spawn_at(side: int, type: int, p: Vector3, dest: Vector3, skin := ""):
	var sq = SquadScript.new(self, next_id, side, type)
	sq.skin = skin
	if test and not D.SQUADS[type].vehicle:
		sq.roles = TEST_ROLES.duplicate()
	next_id += 1
	var dir: Vector3 = (Vector3.ZERO - p).normalized()
	var right := dir.cross(Vector3.UP)
	var n: int = sq.roles.size() if sq.roles.size() > 0 else sq.def.men
	for i in n:
		var sp: Vector3 = snap(p + right * ((i - (n - 1) * 0.5) * 1.3))
		sp.y = 0.0
		var s = add_soldier(sq, sp)
		s.rotation.y = atan2(dir.x, dir.z)
	squads.append(sq)
	sq.move_to(dest)
	ui.refresh()
	return sq

# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if not ready_ok or game_over:
		return
	for sq in squads.duplicate():
		sq.tick(delta)
	for s in structs.duplicate():
		s.tick(delta)
	# إعادة حساب طرق المشي بخيط ثاني حتى اللعبة ما تتقطع لما تبني أو تتهدم بناية
	if rebake and not baking:
		rebake = false
		baking = true
		nav_region.bake_navigation_mesh(true)
	_points(delta)
	_economy(delta)
	_fog(delta)
	if mission != null:
		mission.tick(delta)
	if test:
		_test_tick(delta)
	for ai in ais:
		ai.tick(delta)

func _points(delta: float) -> void:
	for p in points:
		var c := [0, 0]
		for sq in squads:
			# الآليات ما تحتل نقاط
			if sq.retreating or sq.def.vehicle:
				continue
			for s in sq.members:
				if s.position.distance_to(p.pos) < D.CAP_R:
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
	return points.filter(func(p): return p.owner == side).size()

func income(side: int) -> Vector2:
	var own := owned(side)
	var m: float = D.DIFF[D.difficulty].income if side == 1 and not demo else 1.0
	# الطرف المتأخر ياخذ رجال إضافيين حتى يگدر يرجع
	var behind := maxi(0, owned(1 - side) - own)
	return Vector2(1.5 + 1.2 * own + 1.0 * behind, 0.3 + 0.5 * own) * m

func _economy(delta: float) -> void:
	for s in 2:
		var inc := income(s)
		mp[s] += inc.x * delta
		mun[s] += inc.y * delta
		if prod[s] >= 0.0:
			prod[s] -= delta
			if prod[s] < 0.0:
				spawn_squad(s, prod_type[s])
	# النقاط تنزل بس لما طرف يمسك الأغلبية (3 من 5)، حتى المعركة ما تنحسم بسرعة
	if mission != null:
		return
	var diff := owned(0) - owned(1)
	if diff > 0 and owned(0) >= 3:
		tickets[1] -= diff * 0.15 * delta
	elif diff < 0 and owned(1) >= 3:
		tickets[0] -= -diff * 0.15 * delta
	if tickets[0] <= 0.0:
		end_game(1)
	elif tickets[1] <= 0.0:
		end_game(0)

## ضباب الحرب: جنود العدو ما يبينون إلا قرب جنودك أو مبانيك.
func _fog(delta: float) -> void:
	fog_t -= delta
	if fog_t > 0.0 or demo or test:
		return
	fog_t = 0.2
	var eyes: Array = []
	for sq in squads:
		if sq.side == 0:
			for s in sq.members:
				eyes.append(s.position)
	for b in structs:
		if b.side == 0:
			eyes.append(b.position)
	var r2 := D.SIGHT * D.SIGHT
	for sq in squads:
		if sq.side != 1:
			continue
		for e in sq.members:
			var seen := false
			for p in eyes:
				if p.distance_squared_to(e.position) < r2:
					seen = true
					break
			e.spotted = seen
			e.visible = seen and e.house == null
	for h in houses:
		if h.sq != null and h.sq.side == 1:
			var was: bool = h.seen
			h.seen = h.sq.members.any(func(m): return m.spotted)
			if was != h.seen:
				tint_house(h)

func _process(delta: float) -> void:
	if demo and ready_ok:
		demo_t += delta
		var mine: Array = squads.filter(func(sq): return sq.side == 0)
		if not mine.is_empty():
			var c := Vector3.ZERO
			for sq in mine:
				c += sq.center()
			cam_rig.t_pos = cam_rig.t_pos.lerp(c / mine.size(), minf(1.0, 0.8 * delta))
		cam_rig.t_yaw += 0.04 * delta
		cam_rig.t_dist = 34.0 + 10.0 * sin(demo_t * 0.25)
