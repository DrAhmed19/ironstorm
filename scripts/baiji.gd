extends RefCounted
## مهمة القصة الأولى: معركة بيجي.
## مستوحاة من معركة بيجي (تشرين الأول 2014 – تشرين الأول 2015): القوات العراقية تطهّر المدينة
## وتكسر حصار مصفى بيجي، أكبر مصفى بالعراق، وقوات النخبة صامدة بداخله.
## الأماكن والأعداد مبسطة للعب، مو نسخة طبق الأصل من المعركة.

const D := preload("res://scripts/defs.gd")
const MapScript := preload("res://scripts/map.gd")

const TITLE := "معركة بيجي"
const BRIEF := """تشرين الأول 2015 — صلاح الدين

داعش تسيطر على مدينة بيجي وتحاصر مصفى بيجي، أكبر مصفى بالعراق. داخل المصفى قوة صغيرة من القوات الخاصة صامدة من شهور.
مهمتك: تقود قوة من الفرقة الذهبية، تطهّر المدينة شارع شارع، وتوصل للمصفى قبل ما يسقط المدافعين.
انتبه: العدو متحصن بالبيوت، وراح يهجم على المصفى بموجات."""
const STAGES := [
	"احتل مدخل المدينة (أ)",
	"طهّر المدينة: احتل (ب) و(ج)",
	"اكسر الحصار: احتل بوابة المصفى (د)",
	"دمّر مقر داعش داخل المصفى",
]

var g
var stage := -1
var defenders: Array = []
var waves: Array = []
var wave_t := 90.0
var wave_every := 75.0
var supply_t := 30.0

func _init(game) -> void:
	g = game
	# مقر داعش بغرب المصفى، والمدافعين بشرقه
	g.hq_pos[1] = Vector3(34, 0, -50)

func build_map() -> void:
	g.block(Vector3(0, -0.5, 0), Vector3(130, 1, 130), Color(0.58, 0.52, 0.38), "")
	g.make_struct("hq", 0, g.hq_pos[0])
	g.make_struct("hq", 1, g.hq_pos[1])
	for p in [Vector3(-26, 0, 26), Vector3(-6, 0, 6), Vector3(10, 0, -12), Vector3(26, 0, -28)]:
		g.make_point(p)
	for p in g.points:
		var c: Vector3 = p.pos
		MapScript._line(g, c.x, c.z - 4.5, true, 3.0, "heavy")
		MapScript._line(g, c.x - 4.5, c.z, false, 3.0, "light")
		MapScript._line(g, c.x + 4.5, c.z, false, 3.0, "heavy")
	# المدينة: بيوت تنحجز وتنهدم
	for h in [[-16, 16, 6, 5, 6], [-34, 12, 6, 5, 7], [-10, 30, 7, 5, 5], [-20, 2, 6, 5, 7], [6, 6, 6, 6, 6],
			[-6, -10, 7, 5, 6], [8, 22, 6, 5, 6], [20, -2, 6, 5, 6], [0, -26, 6, 6, 7], [-18, -16, 6, 5, 6],
			[22, 12, 5, 5, 6], [-30, -4, 6, 5, 5]]:
		g.make_house(Vector3(h[0], 0, h[1]), Vector3(h[2], h[3], h[4]))
	for w in [[-12, 24, true, 6, "light"], [-26, 8, false, 6, "heavy"], [2, 14, true, 5, "light"], [-14, -4, false, 5, "heavy"],
			[14, -2, false, 5, "light"], [4, -18, true, 6, "heavy"], [-36, 28, false, 5, "light"], [16, -22, true, 4, "light"]]:
		MapScript._line(g, w[0], w[1], w[2], w[3], w[4])
	# المصفى: سور، خزانات كبيرة، ومباني تحكم يتحصن بيها المدافعين
	var steel := Color(0.55, 0.56, 0.55)
	for t in [[40, -28], [48, -36], [44, -50], [52, -52]]:
		g.block(Vector3(t[0], 3.5, t[1]), Vector3(6, 7, 6), steel, "")
	g.block(Vector3(46, 1.0, -56), Vector3(24, 2, 1.2), Color(0.4, 0.4, 0.4), "")
	MapScript._line(g, 21, -46, false, 24.0, "heavy")
	MapScript._line(g, 44, -21, true, 26.0, "heavy")
	g.make_house(Vector3(60, 0, -30), Vector3(6, 5, 6))
	g.make_house(Vector3(58, 0, -42), Vector3(6, 5, 6))

func start() -> void:
	g.mp[0] = 300.0
	g.mun[0] = 80.0
	for p in [Vector3(-40, 0, 34), Vector3(-34, 0, 38), Vector3(-30, 0, 44), Vector3(-44, 0, 32)]:
		if g.build(0, "barracks", p):
			break
	g.mp[0] = 300.0
	for t in [0, 0, 1, 4]:
		g.spawn_squad(0, t)
	# المدافعين داخل المصفى
	for i in 2:
		var sq = _place(0, [0, 1][i], Vector3([60, 58][i], 0, [-30, -42][i]), true)
		defenders.append(sq)
	# مواقع داعش
	_place(1, 0, Vector3(-6, 0, 6), true)
	_place(1, 1, Vector3(-4, 0, 4), false)
	_place(1, 0, Vector3(10, 0, -12), true)
	_place(1, 2, Vector3(12, 0, -10), false)
	g.make_struct("turret", 1, Vector3(14, 0, -16))
	_place(1, 1, Vector3(26, 0, -28), false)
	_place(1, 3, Vector3(28, 0, -26), false)
	_place(1, 4, Vector3(30, 0, -34), false)
	_place(1, 0, Vector3(26, 0, -48), false)
	_place(1, 3, Vector3(28, 0, -54), false)
	# رشاش ثابت يحمي المدافعين
	g.make_struct("turret", 0, Vector3(54, 0, -36))
	for p in g.points:
		p.prog = -1.0
		p.owner = 1
	wave_every = [100.0, 75.0, 55.0][D.difficulty]
	g.ui.briefing(TITLE, BRIEF, STAGES)
	_next()

## يحط فرقة بمكانها مباشرة، وإذا garrison تدخل أقرب بيت.
func _place(side: int, type: int, p: Vector3, garrison: bool):
	var sq = g.spawn_squad(side, type)
	for i in sq.members.size():
		sq.members[i].position = g.snap(p + Vector3((i % 3) * 1.3 - 1.3, 0, (i / 3) * 1.3))
		sq.members[i].path = PackedVector3Array()
	sq.goal = -1
	if garrison:
		var h = g.free_house_near(p, 14.0)
		if h != null:
			sq._enter(h)
			h.sq = sq
	else:
		sq.move_to(p)
	return sq

func _next() -> void:
	stage += 1
	if stage > 0:
		g.mp[0] += 150.0
		g.mun[0] += 40.0
		g.ui.note("✔ " + STAGES[stage - 1] + "  (+150 رجال، +40 ذخيرة)")
	if stage < STAGES.size():
		g.ui.set_objective("الهدف: " + STAGES[stage])

func _done() -> bool:
	match stage:
		0:
			return g.points[0].owner == 0
		1:
			return g.points[1].owner == 0 and g.points[2].owner == 0
		2:
			return g.points[3].owner == 0
	return false

func tick(delta: float) -> void:
	if g.game_over:
		return
	if stage < 3 and _done():
		_next()
	if defenders.all(func(sq): return not sq.alive()):
		g.end_game(1, "سقط المدافعون عن المصفى")
		return
	# إنزال جوي: كل 30 ثانية جندي جديد لكل فرقة مدافعة ناقصة
	supply_t -= delta
	if supply_t <= 0.0:
		supply_t = 30.0
		for sq in defenders:
			if sq.alive() and sq.members.size() < sq.def.men and sq.house != null:
				var s = g.add_soldier(sq, sq.members[0].position)
				s.house = sq.house
				s.visible = false
	# موجات داعش: تهجم على المدافعين أو على أبعد نقطة وصلتها
	wave_t -= delta
	if wave_t <= 0.0:
		wave_t = wave_every
		var n := 1 if stage < 2 else 2
		for i in n:
			var types := [0, 0, 2, 1]
			if g.squads.any(func(q): return q.side == 0 and q.def.vehicle):
				types.append(3)
			var sq = g.spawn_squad(1, types.pick_random())
			sq.goal = -3
			waves.append(sq)
	for sq in waves.duplicate():
		if not sq.alive():
			waves.erase(sq)
			continue
		if sq.idle > 3.0 and not sq.retreating:
			sq.move_to(_wave_target() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func _wave_target() -> Vector3:
	var alive: Array = defenders.filter(func(sq): return sq.alive())
	var front := -1
	for i in g.points.size():
		if g.points[i].owner == 0:
			front = i
	# قبل ما توصل المصفى، أغلب الموجات تضرب قواتك بالمدينة
	if front >= 0 and (alive.is_empty() or randf() < (0.8 if stage < 2 else 0.5)):
		return g.points[front].pos
	return alive[0].center() if not alive.is_empty() else g.hq_pos[0]
