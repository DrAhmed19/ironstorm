extends SkeletonModifier3D
## مسكة السلاح بطريقة الألعاب الكبيرة:
## 1) السلاح مثبّت بالإيد اليمنى بنقطة ثابتة (socket) محسوبة مرة وحدة من وضعية التصويب.
## 2) الإيد اليسرى تنسحب للواقية بـIK (ذراع من عظمتين)، وتترك السلاح بالتعبئة والرمي والإصابة.
## كل سلاح عنده نقاط (المقبض، الواقية، الفوهة) بحجمه الحقيقي، فتبديل السلاح ما يخرب المسكة.

## 0 = يمين + يسار على الواقية، 1 = يمين بس، 2 = السلاح بالإيد اليسرى (رمي قنبلة)، 3 = مو بإيده
var mode := 0
var kick := 0.0
var gun: Node3D
## نقطة الواقية بإحداثيات السلاح (المقبض = الأصل، والسبطانة على -Z)
var fore := Vector3(0, 0.04, -0.3)
var ik_w := 1.0
## جسم الجندي (وجهه على +Z): نصحح اتجاه السلاح الأفقي حتى يأشّر لگدام مثل ما الجندي مصوّب
var body: Node3D

## نقاط التثبيت لكل نوع هيكل (أجسام مختلفة = أطوال مختلفة)
static var sockets := {}
var key := "mixamorig_"

var rh := -1
var lh := -1
var la := -1
var lf := -1
var lm := -1
var ra := -1
var rf := -1
var rm := -1
var sp := -1
## عظام الأصابع: [إبهام، سبابة، وسطى، بنصر، خنصر] × 3 مفاصل، لكل إيد
var fr := []
var fl := []
var rt := -1
var lt := -1
## انحناء المفاصل (درجات). اليمنى: السبابة على الزناد والباقي ملفوف على المقبض. اليسرى: ملفوفة على الواقية
const CURL_R := [[5, 25, 20], [4, 10, 6], [70, 85, 55], [75, 85, 55], [75, 80, 50]]
const CURL_L := [[-25, 5, 5], [70, 55, 35], [72, 55, 35], [75, 55, 35], [78, 55, 35]]
## كف اليسرى بإحداثيات السلاح: الكف لفوگ (يسند الواقية من تحت ومن جهة اليسار)، والأصابع تلف لليمين
## كف اليسرى بإحداثيات السلاح: يواجه السلاح من اليسار وشوية من تحت
var palm_n := Vector3(0.1, 0.99, 0).normalized()
## بُعد خط عظام الكف عن جلد الكف (سُمك نص الإيد): الكف يلزگ بالواقية من تحت
var palm_gap := 0.012
## اتجاه الأصابع المطلوب (إحداثيات السلاح): بالعرض لليمين وشوية لگدام
var palm_across := Vector3(0.6, 0, -0.8).normalized()
## الكف يلزم الواقية من جنبها، مو من تحتها: نرفع الهدف عن نقطة الواقية
var palm_up := 0.0
## الكف شوية لگدام على الواقية (مثل الصور المرجعية)
var palm_fwd := -0.035
## الكف (عَقِب الإيد) على الزاوية التحتانية اليسرى، والأصابع تعبر من تحت وتصعد من اليمين
var palm_side := -0.004
var fingers_on := true
const FINGER_DIST := 22.0
## إيد جسم Swat (مع الكفوف) أكبر من الطبيعي: نصغّر الكف ونقصّر الأصابع شوية
const HAND_S := 0.86
const FINGER_S := 0.9
## رفع السلاح عن الإيد (الآر بي جي على الكتف): السلاح يرتفع، والإيد اليمنى تلحگه بالـIK
var lift := Vector3.ZERO
## الأخمص (إحداثيات السلاح) — يستقر بجيب الكتف اليمين وقت التصويب
var butt := Vector3.INF
var wid := ""
## جيب الكتف: من مفصل الكتف اليمين، لداخل الصدر / لگدام / لجوه (متر)
var pocket_in := 0.04
var pocket_fwd := 0.09
var pocket_down := 0.04
var ra_b := -1
var dbg_pocket := Vector3.ZERO
var dbg_butt := Vector3.ZERO
var la_b := -1
var neck_b := -1
## تعديل نقطة الكف لكل سلاح (يمين/فوگ/لگدام بإحداثيات السلاح)
const PALM_ADJ := {"vhs2": Vector3(0, -0.012, 0), "mp5": Vector3(0, 0, -0.02), "benelli": Vector3(0, -0.005, 0)}
## السلاح الثاني على الظهر (الآر بي جي لما يشيل بندقية، أو البندقية لما يشيل الآر بي جي)
var back: Node3D
var back_off := Transform3D()

static func _pre(sk: Skeleton3D) -> String:
	var h := sk.get_bone_name(0)
	return h.substr(0, h.find("Hips")) if h.find("Hips") >= 0 else "mixamorig_"

func setup(sk: Skeleton3D, g: Node3D, fore_pt: Vector3) -> void:
	var P := _pre(sk)
	key = P
	gun = g
	fore = fore_pt
	rh = sk.find_bone(P + "RightHand")
	lh = sk.find_bone(P + "LeftHand")
	la = sk.find_bone(P + "LeftArm")
	lf = sk.find_bone(P + "LeftForeArm")
	lm = sk.find_bone(P + "LeftHandMiddle1")
	ra = sk.find_bone(P + "RightArm")
	rf = sk.find_bone(P + "RightForeArm")
	rm = sk.find_bone(P + "RightHandMiddle1")
	sp = sk.find_bone(P + "Spine2")
	neck_b = sk.find_bone(P + "Neck")
	_read_gun()
	fr = _fingers(sk, P + "RightHand")
	fl = _fingers(sk, P + "LeftHand")

static func _fingers(sk: Skeleton3D, h: String) -> Array:
	var out := []
	for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
		var ch := []
		for i in [1, 2, 3]:
			ch.append(sk.find_bone(h + f + str(i)))
		out.append(ch)
	return out

## اتجاه الأصابع والكف (بإحداثيات الهيكل). اتجاه الكف نتعلمه مرة وحدة من لفة أصابع ميكسامو نفسها
static var palm_local := {}
func _hand_frame(sk: Skeleton3D, hand: int, chains: Array, left: bool) -> Array:
	var hg: Transform3D = sk.get_bone_global_pose(hand)
	var o: Vector3 = hg.origin
	var m1: Vector3 = sk.get_bone_global_pose(chains[2][0]).origin
	var f: Vector3 = (m1 - o).normalized()
	var k := key + ("L" if left else "R")
	if not palm_local.has(k):
		# طرف الوسطى بالحركة مقابل لو كانت مفرودة: الفرق = اتجاه الكف
		var tip: Vector3 = sk.get_bone_global_pose(chains[2][2]).origin
		var d := tip - m1
		var n0 := d - f * d.dot(f)
		if n0.length() < 0.005:
			var th: Vector3 = (sk.get_bone_global_pose(chains[0][0]).origin - o).normalized()
			n0 = f.cross(th) * (-1.0 if left else 1.0)
		palm_local[k] = hg.basis.inverse() * n0.normalized()
	var n: Vector3 = (hg.basis * palm_local[k]).normalized()
	n = (n - f * n.dot(f)).normalized()
	return [f, n]

## لف الأصابع نحو الكف: كل مفصل يدور حول محور (الأصابع × الكف)
func _curl(sk: Skeleton3D, hand: int, chains: Array, left: bool, curl: Array, w: float) -> void:
	if chains.is_empty() or chains[2][0] < 0:
		return
	_hand_frame(sk, hand, chains, left)
	# نبدأ من أصابع مفرودة (حركة ميكسامو أصلاً بيها لفة)، حتى ما تنلف مرتين
	for ch in chains:
		for b in ch:
			if b >= 0:
				var rq := sk.get_bone_rest(b).basis.get_rotation_quaternion()
				sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(rq, w))
	var fr0 := _hand_frame(sk, hand, chains, left)
	var n: Vector3 = fr0[1]
	# محور مفصل ثابت لكل الإيد (اتجاه الأصابع × الكف): مثل المفصلة الحقيقية.
	# (المحور المحسوب من كل عظمة يصفر لما الإصبع يصير موازي للكف، فالمفاصل الثانية ما تنثني)
	var hinge: Vector3 = fr0[0].cross(n).normalized()
	# نحسب السلسلة بنفسنا (عظمة الأب ما تحدّث أولادها بنفس اللحظة): كل مفصل يدور حول المفصلة بزاويته
	var hg: Transform3D = sk.get_bone_global_pose(hand)
	for k in chains.size():
		var ch: Array = chains[k]
		var pg := hg
		for j in 3:
			var b: int = ch[j]
			if b < 0:
				break
			var lp := Transform3D(Basis(sk.get_bone_pose_rotation(b)), sk.get_bone_pose_position(b))
			var gl := pg * lp
			var ang := deg_to_rad(float(curl[k][j])) * w
			var nb := Basis(hinge, ang) * gl.basis
			sk.set_bone_pose_rotation(b, (pg.basis.inverse() * nb).get_rotation_quaternion())
			pg = Transform3D(nb, gl.origin)

## القاذفات (RPG-7 / AT4): المقبض الأمامي عمودي، فالكف يواجهه من الجنب مثل مسكة المسدس
func _palm_dir() -> Vector3:
	if gun != null and ("rpg" in String(gun.name) or "at4" in String(gun.name)):
		return Vector3(1, 0, 0)
	return palm_n

## تدوير كف اليسرى لفوگ (تحت الواقية) مثل الحقيقي: الدورة الكبيرة على محور الساعد (نص بالساعد ونص بالرسغ)،
## وبعدها تصحيح صغير. هيچ الرسغ ما ينعوج.
func _orient_left(sk: Skeleton3D, gt: Transform3D, w: float) -> void:
	if lf < 0:
		return
	var nd: Vector3 = (gt.basis * _palm_dir()).normalized()
	var fa: Transform3D = sk.get_bone_global_pose(lf)
	var ha: Transform3D = sk.get_bone_global_pose(lh)
	var ax: Vector3 = (ha.origin - fa.origin).normalized()
	var n: Vector3 = _hand_frame(sk, lh, fl, true)[1]
	var np := (n - ax * n.dot(ax)).normalized()
	var ndp := (nd - ax * nd.dot(ax)).normalized()
	var ang := np.signed_angle_to(ndp, ax) * w
	sk.set_bone_global_pose(lf, Transform3D(Basis(ax, ang * 0.5) * fa.basis, fa.origin))
	ha = sk.get_bone_global_pose(lh)
	sk.set_bone_global_pose(lh, Transform3D(Basis(ax, ang * 0.5) * ha.basis, ha.origin))
	# تصحيح صغير باقي (ميلان الكف لگدام/ورا)
	n = _hand_frame(sk, lh, fl, true)[1]
	if n.dot(nd) > -0.5:
		var r := Quaternion().slerp(Quaternion(n, nd), 0.6 * w)
		ha = sk.get_bone_global_pose(lh)
		sk.set_bone_global_pose(lh, Transform3D(Basis(r) * ha.basis, ha.origin))
	# الأصابع بالعرض على الواقية (مو مايلة لگدام)، حتى كل الأصابع تلف عليها والخنصر ما يطلع برا
	var fr1 := _hand_frame(sk, lh, fl, true)
	var f1: Vector3 = fr1[0]
	var n1: Vector3 = fr1[1]
	var fd: Vector3 = gt.basis * palm_across
	fd = (fd - n1 * fd.dot(n1)).normalized()
	var fp := (f1 - n1 * f1.dot(n1)).normalized()
	var yaw := clampf(fp.signed_angle_to(fd, n1), -0.6, 0.6) * w
	ha = sk.get_bone_global_pose(lh)
	sk.set_bone_global_pose(lh, Transform3D(Basis(n1, yaw) * ha.basis, ha.origin))

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or rh < 0:
		return
	if back != null and is_instance_valid(back) and back.get_parent() == sk and sp >= 0:
		back.transform = sk.get_bone_global_pose(sp) * back_off
	if gun == null or mode == 3 or not is_instance_valid(gun) or gun.get_parent() != sk:
		return
	_shrink_hands(sk)
	var hand: Transform3D = sk.get_bone_global_pose(rh)
	var t: Transform3D
	if mode == 2:
		t = sk.get_bone_global_pose(lh) * sockets[key][1]
	else:
		t = hand * sockets[key][0]
	if mode == 0 and body != null:
		# تصحيح التصويب: السبطانة تأشّر باتجاه وجه الجندي (أفقياً)، ونحافظ على ميلانها لفوگ وجوه
		var fw: Vector3 = -t.basis.z
		var want_d: Vector3 = (sk.global_basis.inverse() * body.global_basis.z).normalized()
		# الميلان لفوگ وجوه محدود، حتى بالانبطاح ما يأشّر للگاع
		var fy := clampf(fw.normalized().y, -0.15, 0.25)
		var tgt := Vector3(want_d.x, 0, want_d.z).normalized() * sqrt(1.0 - fy * fy) + Vector3(0, fy, 0)
		var q := Quaternion(fw.normalized(), tgt.normalized())
		t = Transform3D(Basis(Quaternion().slerp(q, 0.85)) * t.basis, t.origin)
	if kick > 0.0:
		# ارتداد: يرجع لورا ويرتفع شوية
		t = t * Transform3D(Basis(Vector3.RIGHT, kick * 0.1), Vector3(0, 0, kick * 0.05))
	if lift != Vector3.ZERO and mode != 2:
		t = t * Transform3D(Basis(), lift)
		_arm_ik(sk, ra, rf, rh, rm, t.origin, 1.0)
	elif mode == 0 and butt != Vector3.INF and ra >= 0 and la >= 0 and neck_b >= 0:
		# الأخمص بجيب الكتف: نزحزح السلاح (بدون ما نغيّر اتجاهه) والإيد اليمنى تلحگه بالـIK
		var sh: Vector3 = sk.get_bone_global_pose(ra).origin
		var med: Vector3 = (sk.get_bone_global_pose(la).origin - sh).normalized()
		var up: Vector3 = (sk.get_bone_global_pose(neck_b).origin - sk.get_bone_global_pose(sp).origin).normalized()
		var fwd: Vector3 = med.cross(up).normalized()
		if fwd.dot(-t.basis.z) < 0.0:
			fwd = -fwd
		var pocket: Vector3 = sh + med * pocket_in + fwd * pocket_fwd - up * pocket_down
		var delta: Vector3 = (pocket - t * butt).limit_length(0.15)
		dbg_pocket = pocket
		dbg_butt = t * butt
		if OS.has_environment("SEATOFF"):
			delta = Vector3.ZERO
		t.origin += delta
		dbg_butt = t * butt
		_arm_ik(sk, ra, rf, rh, rm, t.origin, 1.0)
		if OS.has_environment("GRIPDBG"):
			print("BUTTDBG ", wid, " delta ", delta.snapped(Vector3.ONE * 0.005), " gunframe ", (t.basis.inverse() * delta).snapped(Vector3.ONE * 0.005))
	gun.transform = t
	var want := 1.0 if mode == 0 else 0.0
	ik_w = move_toward(ik_w, want, 0.15)
	# الأصابع بس للجنود القريبين من الكاميرا (البعيد ما تبين أصابعه، ونوفّر على الموبايل)
	var near := fingers_on
	if near:
		var cam := sk.get_viewport().get_camera_3d()
		near = cam == null or cam.global_position.distance_squared_to(sk.global_position) < FINGER_DIST * FINGER_DIST
	if ik_w > 0.01:
		if near:
			_orient_left(sk, t, ik_w)
			_arm_ik(sk, la, lf, lh, lm, t * (fore + Vector3(palm_side, palm_up, -palm_fwd) + PALM_ADJ.get(wid, Vector3.ZERO)) - (t.basis * _palm_dir()).normalized() * palm_gap, ik_w)
			_curl(sk, lh, fl, true, CURL_L, ik_w)
			if OS.has_environment("GRIPDBG"):
				var gi := t.affine_inverse()
				var H: Vector3 = sk.get_bone_global_pose(lh).origin
				var dd := {}
				for nm in ["Middle1", "Middle2", "Middle3", "Middle4", "Thumb1", "Thumb2", "Thumb3", "Thumb4"]:
					dd[nm] = (gi * sk.get_bone_global_pose(sk.find_bone(key + "LeftHand" + nm)).origin).snapped(Vector3.ONE * 0.005)
				dd["hand"] = (gi * H).snapped(Vector3.ONE * 0.005)
				dd["fore"] = fore
				var fr1 := _hand_frame(sk, lh, fl, true)
				dd["f"] = (gi.basis * fr1[0]).snapped(Vector3.ONE * 0.01)
				dd["n"] = (gi.basis * fr1[1]).snapped(Vector3.ONE * 0.01)
				dd["elbow"] = (gi * sk.get_bone_global_pose(lf).origin).snapped(Vector3.ONE * 0.005)
				print("GRIPDBG ", dd)
		else:
			_arm_ik(sk, la, lf, lh, lm, t * fore, ik_w)
	if near and mode != 2:
		_curl(sk, rh, fr, false, CURL_R, 1.0)

## كف الإيد يوصل لنقطة: حل الذراع بعظمتين ويبقى الكوع بنفس اتجاهه
func _arm_ik(sk: Skeleton3D, b_up: int, b_fo: int, b_ha: int, b_mid: int, palm_target: Vector3, w: float) -> void:
	if b_up < 0 or b_fo < 0 or b_ha < 0:
		return
	var up: Transform3D = sk.get_bone_global_pose(b_up)
	var fo: Transform3D = sk.get_bone_global_pose(b_fo)
	var ha: Transform3D = sk.get_bone_global_pose(b_ha)
	var a: Vector3 = up.origin
	var b: Vector3 = fo.origin
	var c: Vector3 = ha.origin
	# الهدف للرسغ: نطرح فرق الكف عن الرسغ
	var palm_off := Vector3.ZERO
	if b_mid >= 0:
		palm_off = (sk.get_bone_global_pose(b_mid).origin - c) * 0.55
	var tgt: Vector3 = c.lerp(palm_target - palm_off, w)
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var d := clampf(a.distance_to(tgt), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := (tgt - a).normalized()
	var pole := (b - a) - dir * (b - a).dot(dir)
	if pole.length() < 0.0001:
		pole = Vector3.DOWN
	pole = pole.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var nb: Vector3 = a + dir * (l1 * cos_a) + pole * (l1 * sqrt(1.0 - cos_a * cos_a))
	var q1 := Quaternion((b - a).normalized(), (nb - a).normalized())
	sk.set_bone_global_pose(b_up, Transform3D(Basis(q1) * up.basis, a))
	var c1: Vector3 = nb + Basis(q1) * (c - b)
	var nt: Vector3 = a + dir * d
	var q2 := Quaternion((c1 - nb).normalized(), (nt - nb).normalized())
	sk.set_bone_global_pose(b_fo, Transform3D(Basis(q2) * Basis(q1) * fo.basis, nb))
	sk.set_bone_global_pose(b_ha, Transform3D(ha.basis, nt))

## حساب نقطة التثبيت مرة وحدة: من آخر صورة لحركة الرمي (وضعية تصويب)، المقبض بكف اليمنى،
## والعصا المعيارية (واقيتها على 30 سم لگدام و4 سم فوگ) تأشّر لكف اليسرى.
static func calibrate(sk: Skeleton3D, anim: Animation) -> void:
	var P := _pre(sk)
	if sockets.has(P):
		return
	var t := anim.length
	var g := _pose_at(sk, anim, t)
	var rh_i := sk.find_bone(P + "RightHand")
	var lh_i := sk.find_bone(P + "LeftHand")
	var pr := _palm(sk, g, rh_i, P + "RightHandMiddle1")
	var pl := _palm(sk, g, lh_i, P + "LeftHandMiddle1")
	var stick_fore := Vector3(0, 0.04, -0.30)
	var dir := (pl - pr).normalized()
	var b := Basis.looking_at(dir, Vector3.UP)
	# الواقية أعلى من خط المقبض بشوية، فنميل السبطانة لتحت بنفس الزاوية حتى الواقية توصل للكف
	var elev := atan2(stick_fore.y, -stick_fore.z)
	b = Basis(b.x, -elev) * b
	var aim := Transform3D(b, pr)
	sockets[P] = [g[rh_i].affine_inverse() * aim, g[lh_i].affine_inverse() * aim]

static func _palm(sk: Skeleton3D, g: Array, hand: int, mid_name: String) -> Vector3:
	var m := sk.find_bone(mid_name)
	if m < 0:
		return g[hand].origin
	return g[hand].origin.lerp(g[m].origin, 0.55)

## وضعية كل العظام بلحظة معينة من الحركة، بدون ما نحتاج المشهد يشتغل
static func _pose_at(sk: Skeleton3D, anim: Animation, t: float) -> Array:
	var n := sk.get_bone_count()
	var pos := []
	var rot := []
	var scl := []
	for i in n:
		var r := sk.get_bone_rest(i)
		pos.append(r.origin)
		rot.append(r.basis.get_rotation_quaternion())
		scl.append(r.basis.get_scale())
	for tr in anim.get_track_count():
		var p := str(anim.track_get_path(tr))
		var bi := sk.find_bone(p.get_slice(":", 1))
		if bi < 0:
			continue
		match anim.track_get_type(tr):
			Animation.TYPE_POSITION_3D:
				pos[bi] = anim.position_track_interpolate(tr, t)
			Animation.TYPE_ROTATION_3D:
				rot[bi] = anim.rotation_track_interpolate(tr, t)
			Animation.TYPE_SCALE_3D:
				scl[bi] = anim.scale_track_interpolate(tr, t)
	var g := []
	g.resize(n)
	for i in n:
		var local := Transform3D(Basis(rot[i]).scaled(scl[i]), pos[i])
		var par := sk.get_bone_parent(i)
		g[i] = local if par < 0 else g[par] * local
	return g

## تبديل السلاح: اللي بالإيد يروح للظهر، واللي على الظهر ينزل للإيد
func _shrink_hands(sk: Skeleton3D) -> void:
	for h in [rh, lh]:
		if h >= 0:
			sk.set_bone_pose_scale(h, Vector3.ONE * HAND_S)
	for chains in [fr, fl]:
		for k in range(1, chains.size()):
			var b: int = chains[k][0]
			if b >= 0:
				sk.set_bone_pose_scale(b, Vector3.ONE * FINGER_S)

func _read_gun() -> void:
	butt = Vector3.INF
	wid = ""
	if gun != null:
		butt = gun.get_meta("butt", Vector3.INF)
		wid = str(gun.get_meta("wid", ""))

func swap(new_gun: Node3D, new_fore: Vector3, new_lift: Vector3, new_back: Node3D, new_back_off: Transform3D) -> void:
	gun = new_gun
	fore = new_fore
	lift = new_lift
	_read_gun()
	back = new_back
	back_off = new_back_off
