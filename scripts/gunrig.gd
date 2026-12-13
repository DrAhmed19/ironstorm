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
## رفع السلاح عن الإيد (الآر بي جي على الكتف): السلاح يرتفع، والإيد اليمنى تلحگه بالـIK
var lift := Vector3.ZERO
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

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or rh < 0:
		return
	if back != null and is_instance_valid(back) and back.get_parent() == sk and sp >= 0:
		back.transform = sk.get_bone_global_pose(sp) * back_off
	if gun == null or mode == 3 or not is_instance_valid(gun) or gun.get_parent() != sk:
		return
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
	gun.transform = t
	var want := 1.0 if mode == 0 else 0.0
	ik_w = move_toward(ik_w, want, 0.15)
	if ik_w > 0.01:
		_arm_ik(sk, la, lf, lh, lm, t * fore, ik_w)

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
func swap(new_gun: Node3D, new_fore: Vector3, new_lift: Vector3, new_back: Node3D, new_back_off: Transform3D) -> void:
	gun = new_gun
	fore = new_fore
	lift = new_lift
	back = new_back
	back_off = new_back_off
