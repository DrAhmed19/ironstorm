extends RefCounted
## القائد الآلي: يبني ثكنة ورشاشات، يطلّع فرق متنوعة، يحتل النقاط، يهاجم المقر، وينسحب لما يخسر.

const D := preload("res://scripts/defs.gd")

var game
var side := 1
var t := 2.0
## بالمهمات: العدو ما يبني ولا يطلّع، بس يدافع عن مواقعه
var passive := false

func _init(g, s: int, p := false) -> void:
	game = g
	side = s
	passive = p

func tick(delta: float) -> void:
	t -= delta
	if t > 0.0:
		return
	t = D.DIFF[D.difficulty].think if side == 1 else 1.0
	if passive:
		_defend()
		return
	_economy()
	_command()

func _defend() -> void:
	for sq in game.squads:
		if sq.side != side or not sq.alive() or sq.goal == -3:
			continue
		if randf() < 0.5:
			sq.throw_nade()
		if sq.house != null or sq.idle < 2.0:
			continue
		var threat := _threatened(sq.center())
		if threat >= 0 and sq.goal != threat:
			sq.goal = threat
			sq.move_to(game.points[threat].pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))

func _economy() -> void:
	var g = game
	if not g.has_struct(side, "barracks"):
		if g.mp[side] >= D.BUILD.barracks.mp:
			_place("barracks", g.rally(side), 9.0)
		# يجمع فلوس للثكنة بدل ما يصرفها كلها على رماة
		if g.squad_count(side) >= 2:
			return
	elif not g.has_struct(side, "factory") and g.squad_count(side) >= 4 and g.mp[side] >= D.BUILD.factory.mp and g.mun[side] >= D.BUILD.factory.mun:
		_place("factory", g.rally(side), 10.0)
	elif g.count_struct(side, "turret") < 2 and g.mp[side] >= 200.0 and g.mun[side] >= D.BUILD.turret.mun and randf() < 0.25:
		var spots: Array = [g.rally(side)]
		for p in g.points:
			if p.owner == side:
				spots.append(p.pos)
		_place("turret", spots.pick_random(), 6.0)
	var type := 0
	if g.has_struct(side, "barracks"):
		var have := [0, 0, 0, 0, 0, 0]
		for sq in g.squads:
			if sq.side == side:
				have[sq.type] += 1
		var enemy_armor: bool = g.squads.any(func(q): return q.side != side and q.def.vehicle)
		if enemy_armor and have[3] == 0 and g.mun[side] >= D.SQUADS[3].mun:
			type = 3
		elif have[1] == 0:
			type = 1
		elif have[5] == 0 and g.has_struct(side, "factory") and g.mun[side] >= D.SQUADS[5].mun:
			type = 5
		elif have[4] == 0 and g.mun[side] >= D.SQUADS[4].mun + 20:
			type = 4
		else:
			type = 2 if have[2] < have[0] else 0
	g.request_squad(side, type)

## نقطة نملكها (أو نحتلها) وعليها جنود عدو، قريبة من هالفرقة. وإلا -1.
func _threatened(from: Vector3) -> int:
	var g = game
	var best := -1
	var bd := 40.0
	for i in g.points.size():
		var p = g.points[i]
		if p.owner != side and p.prog * (1.0 if side == 0 else -1.0) <= 0.3:
			continue
		var d: float = from.distance_to(p.pos)
		if d > bd:
			continue
		for sq in g.squads:
			if sq.side != side and sq.members.any(func(m): return m.position.distance_to(p.pos) < D.CAP_R + 6.0):
				best = i
				bd = d
				break
	return best

func _place(kind: String, around: Vector3, r: float) -> void:
	for i in 12:
		if game.build(side, kind, around + Vector3(randf_range(-r, r), 0, randf_range(-r, r))):
			return

func _command() -> void:
	var g = game
	var mine: Array = g.squads.filter(func(sq): return sq.side == side)
	var attack_ok := mine.size() >= 4
	var taken := {}
	for sq in mine:
		if sq.goal >= 0:
			taken[sq.goal] = taken.get(sq.goal, 0) + 1
	for sq in mine:
		# goal = -3: فرقة تتحكم بيها المهمة
		if sq.retreating or not sq.alive() or sq.goal == -3:
			continue
		var broken: bool = sq.members.size() <= 1 and sq.def.men > 2
		if broken or sq.health() < 0.25 or (sq.pinned() and sq.health() < 0.5):
			sq.retreat()
			continue
		if randf() < 0.5:
			sq.throw_nade()
		if sq.idle < 1.5:
			continue
		if sq.house != null:
			if randf() > 0.1:
				continue
		elif sq.goal >= 0 and g.points[sq.goal].owner == side:
			var h = g.free_house_near(sq.center(), 16.0)
			if h != null and randf() < (0.7 if sq.def.id == "mg" else 0.3):
				sq.garrison(h)
				continue
		if attack_ok and sq.id % 3 == 0:
			if sq.goal != -2:
				sq.goal = -2
				var eh: Vector3 = g.hq_pos[1 - side]
				sq.move_to(eh + (Vector3.ZERO - eh).normalized() * 10.0)
			continue
		var cur: int = sq.goal
		# الدفاع: إذا نقطة إلنا عليها عدو، اللي قريب يروح يدافع
		var threat := _threatened(sq.center())
		if threat >= 0 and threat != cur:
			if cur >= 0:
				taken[cur] = taken.get(cur, 1) - 1
			taken[threat] = taken.get(threat, 0) + 1
			sq.goal = threat
			sq.move_to(g.points[threat].pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
			continue
		if cur >= 0 and g.points[cur].owner != side:
			continue
		var c: Vector3 = sq.center()
		var best := -1
		var bs := 1e9
		for i in g.points.size():
			var p = g.points[i]
			var full: bool = p.owner == side and absf(p.prog) >= 1.0
			var sc: float = c.distance_to(p.pos) + (60.0 if full else 0.0)
			if p.owner == 1 - side:
				# نقطة العدو: يهجمون سوا، الثاني يلحق الأول بدل ما كل واحد يروح وحده
				sc += 25.0 - taken.get(i, 0) * 25.0
			else:
				sc += taken.get(i, 0) * 30.0
			if sc < bs:
				bs = sc
				best = i
		if best >= 0 and best != cur:
			if cur >= 0:
				taken[cur] -= 1
			taken[best] = taken.get(best, 0) + 1
			sq.goal = best
			sq.move_to(g.points[best].pos + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
