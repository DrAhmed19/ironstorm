extends RefCounted
## فرقة: جنود يتحركون سوا، يختارون الغطاء، يتثبتون تحت النار، ينسحبون، ويرمون قنابل.

const D := preload("res://scripts/defs.gd")

var game
var id := 0
var side := 0
var type := 0
## سكن الفرقة (golden/army/pmf/police…)، فارغ = سكن الطرف
var skin := ""
## أدوار الجنود بالفرقة المختلطة (rifle/mg/rpg/assault)، فارغ = كلهم نفس نوع الفرقة
var roles := []
var def: Dictionary
var members: Array = []
var sup := 0.0
var retreating := false
var nade_cd := 0.0
var idle := 0.0
var goal := -1
var heal_t := 0.0
var house = null
var house_goal = null

func _init(g, i: int, s: int, t: int) -> void:
	game = g
	id = i
	side = s
	type = t
	def = D.SQUADS[t]

func alive() -> bool:
	return not members.is_empty()

func center() -> Vector3:
	var c := Vector3.ZERO
	for m in members:
		c += m.position
	return c / maxi(1, members.size())

func moving() -> bool:
	for m in members:
		if m.is_moving():
			return true
	return false

func suppressed() -> bool:
	return not retreating and sup >= 30.0

func pinned() -> bool:
	return not retreating and sup >= 65.0

func health() -> float:
	var h := 0.0
	for m in members:
		h += m.hp
	return h / (def.hp * def.men)

func add_sup(v: float) -> void:
	if not retreating and not def.vehicle:
		sup = minf(100.0, sup + v)

func state_text() -> String:
	if retreating:
		return "تنسحب"
	if house != null:
		return "متحصنة"
	if house_goal != null:
		return "تدخل البناية"
	if pinned():
		return "مثبّتة!"
	if suppressed():
		return "تحت النار"
	if moving():
		return "تتحرك"
	return ""

func move_to(dest: Vector3, show := false) -> void:
	retreating = false
	_move(dest, show)

func retreat() -> void:
	goal = -1
	_move(game.rally(side), false)
	retreating = true
	sup = 0.0

## كل جندي ياخذ أقرب مكان غطاء فارغ يحميه من جهة العدو، والباقي يتوزعون حول النقطة.
func _move(dest: Vector3, show: bool) -> void:
	exit_house()
	if house_goal != null:
		if house_goal.sq == self:
			house_goal.sq = null
		game.tint_house(house_goal)
		house_goal = null
	dest = game.snap(dest)
	idle = 0.0
	for m in members:
		m.release_cover()
	var enemy_dir: Vector3 = (game.hq_pos[1 - side] - dest).normalized()
	var cands := []
	for c in game.cover_spots:
		if def.vehicle:
			break
		if c.dead or c.by != null:
			continue
		var d: float = c.pos.distance_to(dest)
		if d > 6.5:
			continue
		var sc: float = d + (0.0 if c.n.dot(enemy_dir) < 0.0 else 7.0) - (1.0 if c.kind == "heavy" else 0.0)
		cands.append([sc, c])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var goals := []
	for i in members.size():
		if i < cands.size():
			goals.append({"p": cands[i][1].pos, "c": cands[i][1]})
		else:
			var ang := TAU * i / members.size() + 0.4
			goals.append({"p": game.snap(dest + Vector3(cos(ang), 0, sin(ang)) * 1.6), "c": null})
	var pool := members.duplicate()
	for g in goals:
		var best = null
		var bd := 1e9
		for m in pool:
			var d: float = m.position.distance_to(g.p)
			if d < bd:
				bd = d
				best = m
		pool.erase(best)
		if g.c != null:
			g.c.by = best
		best.go(game.path(best.position, g.p), g.c)
		if show:
			game.fx.mark(g.p, g.c.kind if g.c != null else "")
	if show:
		game.fx.ping(dest)

## تمشي لباب البناية وتدخلها. البناية تنحجز إلها من هسه.
func garrison(h) -> bool:
	if house == h:
		return true
	if def.vehicle or h.sq != null:
		return false
	_move(h.door, false)
	retreating = false
	house_goal = h
	h.sq = self
	game.tint_house(h)
	return true

func _enter(h) -> void:
	house = h
	house_goal = null
	var n := members.size()
	var hs: Vector3 = h.size * 0.5 + Vector3(0.3, 0, 0.3)
	for i in n:
		var m = members[i]
		m.release_cover()
		m.path = PackedVector3Array()
		m.path_i = 0
		m.house = h
		var dir := Vector3(cos(TAU * i / n + 0.3), 0, sin(TAU * i / n + 0.3))
		var k: float = minf(hs.x / maxf(absf(dir.x), 0.001), hs.z / maxf(absf(dir.z), 0.001))
		m.position = h.pos + dir * k
		m.visible = false
	game.tint_house(h)

func exit_house() -> void:
	if house == null:
		return
	var h = house
	house = null
	h.sq = null
	for m in members:
		m.house = null
		m.position = game.snap(h.door + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
		m.visible = side == 0 or game.demo or m.spotted
	game.tint_house(h)

func nade_target():
	if not def.nade or nade_cd > 0.0 or retreating or game.mun[side] < D.NADE.mun:
		return null
	var best = null
	var bs := 1e9
	for m in members:
		for osq in game.squads:
			if osq.side == side:
				continue
			for e in osq.members:
				if side == 0 and not e.spotted:
					continue
				var d: float = m.position.distance_to(e.position)
				if d > D.NADE.reach:
					continue
				# القنبلة أحسن شي ضد اللي متخبي ورا غطاء
				var sc: float = d - (6.0 if e.cover != null else 0.0) - osq.members.size()
				if sc < bs:
					bs = sc
					best = [m, e]
	return best

func throw_nade() -> bool:
	var t = nade_target()
	if t == null:
		return false
	game.mun[side] -= D.NADE.mun
	nade_cd = D.NADE.cd
	t[0].throw_at(t[1].position)
	return true

func tick(delta: float) -> void:
	nade_cd = maxf(0.0, nade_cd - delta)
	sup = maxf(0.0, sup - (30.0 if retreating else 12.0) * delta)
	var mv := false
	for m in members.duplicate():
		m.tick(delta)
		if is_instance_valid(m) and not m.dead and m.is_moving():
			mv = true
	idle = 0.0 if mv else idle + delta
	if not alive():
		return
	if house_goal != null and not house_goal in game.houses:
		house_goal = null
	if house_goal != null and not mv and Vector2(center().x - house_goal.door.x, center().z - house_goal.door.z).length() < 4.0:
		_enter(house_goal)
	var home: bool = center().distance_to(game.hq_pos[side]) < 17.0
	if retreating and home and not mv:
		retreating = false
	if home and not retreating:
		for m in members:
			m.hp = minf(def.hp, m.hp + 8.0 * delta)
		if members.size() < def.men:
			heal_t += delta
			if heal_t >= 2.5 and game.mp[side] >= D.REINFORCE:
				heal_t = 0.0
				game.mp[side] -= D.REINFORCE
				game.add_soldier(self, game.snap(members[0].position + Vector3(1, 0, 1)))
				game.ui.refresh()
