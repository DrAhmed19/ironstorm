extends Node
## أداة فحص للمطور فقط (تشتغل بـ--shots): تصور الجنود من زوايا مختلفة وتحفظ الصور.

var game
var t := 3.0
var n := 0
var out := "/tmp/shots"
var who = null
var maxn := 40
var every := 0.6
var follow_side := 0
var pin_at := -1
var pick := 0
var throw_at := -1
var force_flash := false
var member := 0
var dist := 6.5

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			maxn = int(a.substr(4))
		elif a.begins_with("--every="):
			every = float(a.substr(8))
		elif a.begins_with("--wait="):
			t = float(a.substr(7))
		elif a.begins_with("--throw="):
			throw_at = int(a.substr(8))
		elif a.begins_with("--dist="):
			dist = float(a.substr(7))
		elif a.begins_with("--member="):
			member = int(a.substr(9))
		elif a == "--flash":
			force_flash = true
		elif a.begins_with("--pin="):
			pin_at = int(a.substr(6))
		elif a.begins_with("--pick="):
			pick = int(a.substr(7))
		elif a.begins_with("--side="):
			follow_side = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out)

func _process(delta: float) -> void:
	if game == null or not game.ready_ok:
		return
	if who == null or not is_instance_valid(who) or who.dead:
		who = null
		var k := 0
		for sq in game.squads:
			if sq.side == follow_side and not sq.members.is_empty() and not sq.def.vehicle:
				if k == pick:
					who = sq.members[mini(member, sq.members.size() - 1)]
					break
				k += 1
	if who != null and is_instance_valid(who):
		game.cam_rig.t_pos = who.position
		game.cam_rig.t_dist = dist
		game.cam_rig.t_yaw = deg_to_rad(-45.0 + 120.0 * (n % 3))
	t -= delta
	if t > 0.0:
		return
	t = every
	if n == throw_at and who != null and is_instance_valid(who):
		who.throw_at(who.position + Vector3(sin(who.rotation.y), 0, cos(who.rotation.y)) * 12.0)
	if force_flash and who != null and is_instance_valid(who) and not who.dead:
		who.flash_mi.visible = true
		who.flash_t = 0.2
		await RenderingServer.frame_post_draw
	if n == pin_at and who != null and is_instance_valid(who):
		who.sq.sup = 999.0
	var img := get_viewport().get_texture().get_image()
	img.save_jpg("%s/%03d.jpg" % [out, n], 0.85)
	if who != null and is_instance_valid(who):
		var nd := 999.0
		for q in game.squads:
			if q.side != who.side:
				for e in q.members:
					nd = minf(nd, e.position.distance_to(who.position))
		print("enemy %.1f at %s" % [nd, who.position])
		if who.rig.size() > 0:
			var sk: Skeleton3D = who.rig[0]
			var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(0).origin
			print("  dead=%s vis=%s hips=%s mark=%s disc=%s" % [who.dead, who.is_visible_in_tree(), hips, who.mark.visible, who.disc.visible])
		print("SHOT %03d %s pose=%s mag=%d tgt=%s mv=%s pin=%s arm=%s rt=%.1f" % [n, who.anim_now, who.pose, who.mag, who.target != null, who.is_moving(), who.sq.pinned(), who.arm, who.rocket_t])
	n += 1
	if n >= maxn:
		get_tree().quit()
