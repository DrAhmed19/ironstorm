extends Node3D
## المختبر: ساحة فاضية بيها جندي واحد. تشغّل كل حركة وكل صوت وكل مؤثر لوحده، وتدوّر الكاميرا حوله.
## أي شي جديد للجندي ينجرب هنا قبل المعركة.
## للفحص الآلي: `-- --lab-shots=<مجلد>` يصوّر كل حركة بعدة لحظات ومن عدة زوايا، وبعدين يطلع.
##   `--lab-anims=idle,run` يحدد الحركات، و`--lab-side=1` و`--lab-kind=mg` الجيش والسلاح.

const Char := preload("res://scripts/character.gd")
const Kit := preload("res://scripts/meshkit.gd")
const Assets := preload("res://scripts/assets.gd")
const UIScript := preload("res://scripts/ui.gd")
const Scenery := preload("res://scripts/scenery.gd")

const KINDS := ["rifle", "mg", "rpg"]
const KIND_NAMES := {"rifle": "بندقية", "mg": "رشاش", "rpg": "آر بي جي"}
const SIDE_NAMES := ["الفرقة الذهبية", "العدو"]
const SPEEDS := [1.0, 0.5, 0.25]
## زوايا الكاميرا: [الاسم، الدوران حول الجندي، الميلان، المسافة]
const VIEWS := [
	["أمام", 20.0, 8.0, 3.2],
	["جنب", 90.0, 8.0, 3.2],
	["ورا", 200.0, 12.0, 3.2],
	["فوگ", 45.0, 60.0, 4.0],
	["اللعبة", -45.0, 48.0, 22.0],
]

var side := 0
var kind := "rifle"
var anim_name := "idle"
var speed_i := 0
var paused := false

var holder: Node3D
var model: Node3D
var ap: AnimationPlayer
var rig: Array = []

var cam: Camera3D
var yaw := 20.0
var pitch := 8.0
var dist := 3.2
var focus := Vector3(0, 1.0, 0)
var drag_ids := {}
var pinch_d := 0.0

var ui: CanvasLayer
var info: Label
var anim_box: VBoxContainer
var anim_btns := {}
var side_b: Button
var kind_b: Button
var speed_b: Button
var pause_b: Button
var scrub: HSlider
var scrubbing := false

func _ready() -> void:
	_env()
	_stage()
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 300.0
	add_child(cam)
	cam.current = true
	var shots := _arg("lab-shots")
	if shots != "":
		# الفحص الآلي ما يعلگ أبداً: إذا صار خطأ يطلع بعد دقيقتين
		get_tree().create_timer(120.0).timeout.connect(get_tree().quit.bind(1))
		side = int(_arg("lab-side", "0"))
		kind = _arg("lab-kind", "rifle")
	if not Char.available():
		_no_assets()
		return
	_spawn()
	if shots != "":
		_shots.call_deferred(shots)
		return
	_ui()
	_play(anim_name)
	_view(0)

func _arg(k: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=", true, 1)[1]
	return def

# ---------------------------------------------------------------- الساحة

func _env() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var real_sky = Assets.sky_material()
	if real_sky != null:
		sky.sky_material = real_sky
	else:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.32, 0.5, 0.75)
		sm.sky_horizon_color = Color(0.78, 0.76, 0.7)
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
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

## أرض رملية، خطوط كل متر حتى تبين القياسات، وغطاء (جدار واطي وأكياس رمل) حتى نجرب الجلوس وراه.
func _stage() -> void:
	var gm := PlaneMesh.new()
	gm.size = Vector2(60, 60)
	var g := MeshInstance3D.new()
	g.mesh = gm
	var real_ground = Assets.ground_material()
	if real_ground != null:
		real_ground = real_ground.duplicate()
		real_ground.uv1_scale = Vector3(12, 12, 12)
	g.material_override = real_ground if real_ground != null else Scenery.ground_material(Color(0.6, 0.53, 0.38))
	add_child(g)
	var lines := []
	var lc := Color(0.25, 0.22, 0.18)
	for i in range(-5, 6):
		lines.append([Kit.box(Vector3(10, 0.004, 0.015)), Kit.at(Vector3(0, 0.003, i)), lc])
		lines.append([Kit.box(Vector3(0.015, 0.004, 10)), Kit.at(Vector3(i, 0.003, 0)), lc])
	# جدار واطي (متر) يسار الجندي، وأكياس رمل يمينه
	lines.append([Kit.box(Vector3(2.0, 1.0, 0.3)), Kit.at(Vector3(-2.5, 0.5, 1.2)), Color(0.72, 0.66, 0.55)])
	for i in 4:
		lines.append([Kit.box(Vector3(0.55, 0.22, 0.35)), Kit.at(Vector3(2.0 + i * 0.5, 0.11, 1.2)), Color(0.55, 0.5, 0.36)])
		if i < 3:
			lines.append([Kit.box(Vector3(0.55, 0.22, 0.35)), Kit.at(Vector3(2.25 + i * 0.5, 0.33, 1.2)), Color(0.58, 0.52, 0.38)])
	# عمود طوله 1.8 متر للمقارنة
	lines.append([Kit.box(Vector3(0.05, 1.8, 0.05)), Kit.at(Vector3(1.2, 0.9, -0.8)), Color(0.85, 0.2, 0.15)])
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.merge("lab_stage", lines)
	add_child(mi)

func _no_assets() -> void:
	var l := Label.new()
	l.text = "ملفات الجندي (ميكسامو) مو موجودة بهذي النسخة"
	l.add_theme_font_size_override("font_size", 28)
	var c := CanvasLayer.new()
	add_child(c)
	c.add_child(l)
	UIScript.place(l, Vector2(0.5, 0.5), Vector2(-300, -20), Vector2(600, 40))
	_back_button(c)

# ---------------------------------------------------------------- الجندي

func _spawn() -> void:
	if holder != null:
		holder.queue_free()
	holder = Node3D.new()
	add_child(holder)
	var r: Array = Char.make(Color.WHITE, side, Kit.box(Vector3(0.07, 0.07, 0.75)), kind)
	model = r[0]
	ap = r[1]
	rig = r.slice(2)
	holder.add_child(model)
	if rig[1] is MeshInstance3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.08, 0.08, 0.08)
		rig[1].material_override = m

func _play(n: String) -> void:
	anim_name = n
	ap.play("s/" + n, 0.15)
	ap.speed_scale = 0.0 if paused else SPEEDS[speed_i]
	for k in anim_btns:
		anim_btns[k].button_pressed = k == n

func _process(_delta: float) -> void:
	if ap == null:
		return
	if not rig.is_empty():
		Char.aim_gun(rig[0], rig[1], rig[2], rig[3])
	if info != null:
		var a := ap.get_animation("s/" + anim_name)
		var t := ap.current_animation_position
		info.text = "%s   %.2f / %.2f ث   %s · %s" % [anim_name, t, a.length, SIDE_NAMES[side], KIND_NAMES[kind]]
		if not scrubbing:
			scrub.set_value_no_signal(t / maxf(a.length, 0.01))

# ---------------------------------------------------------------- الكاميرا

func _view(i: int) -> void:
	yaw = VIEWS[i][1]
	pitch = VIEWS[i][2]
	dist = VIEWS[i][3]
	_cam()

func _cam() -> void:
	pitch = clampf(pitch, -5.0, 85.0)
	dist = clampf(dist, 1.2, 40.0)
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	var off := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * dist
	cam.position = focus + off
	cam.look_at(focus)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			drag_ids[ev.index] = ev.position
		else:
			drag_ids.erase(ev.index)
		pinch_d = 0.0
	elif ev is InputEventScreenDrag:
		drag_ids[ev.index] = ev.position
		if drag_ids.size() >= 2:
			var ps: Array = drag_ids.values()
			var d: float = ps[0].distance_to(ps[1])
			if pinch_d > 0.0:
				dist *= pinch_d / maxf(d, 1.0)
			pinch_d = d
		else:
			yaw -= ev.relative.x * 0.3
			pitch += ev.relative.y * 0.2
		_cam()
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and DisplayServer.get_name() != "Android":
		yaw -= ev.relative.x * 0.3
		pitch += ev.relative.y * 0.2
		_cam()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist *= 0.9
			_cam()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist *= 1.1
			_cam()

# ---------------------------------------------------------------- الواجهة

func _ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.theme = UIScript.make_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	UIScript.place(info, Vector2(0, 0), Vector2(16, 12), Vector2(760, 40))
	root.add_child(info)
	# الحركات: عمود يمين الشاشة
	var sc := ScrollContainer.new()
	UIScript.place(sc, Vector2(1, 0), Vector2(-250, 12), Vector2(238, 560))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	anim_box = VBoxContainer.new()
	anim_box.add_theme_constant_override("separation", 6)
	sc.add_child(anim_box)
	for k in Char.ANIMS:
		var b := _b(k, Vector2(220, 52), _play.bind(k))
		b.toggle_mode = true
		anim_box.add_child(b)
		anim_btns[k] = b
	# الأعلى: الجيش، السلاح، السرعة، إيقاف
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	UIScript.place(top, Vector2(0, 0), Vector2(16, 60), Vector2(900, 56))
	root.add_child(top)
	side_b = _b(SIDE_NAMES[side], Vector2(190, 52), _toggle_side)
	kind_b = _b(KIND_NAMES[kind], Vector2(140, 52), _cycle_kind)
	speed_b = _b("سرعة ×1", Vector2(140, 52), _cycle_speed)
	pause_b = _b("إيقاف", Vector2(110, 52), _toggle_pause)
	for b in [side_b, kind_b, speed_b, pause_b]:
		top.add_child(b)
	# الأسفل: زوايا الكاميرا وشريط الوقت
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 8)
	UIScript.place(bot, Vector2(0, 1), Vector2(130, -68), Vector2(700, 56))
	root.add_child(bot)
	for i in VIEWS.size():
		bot.add_child(_b(VIEWS[i][0], Vector2(100, 52), _view.bind(i)))
	scrub = HSlider.new()
	scrub.min_value = 0.0
	scrub.max_value = 1.0
	scrub.step = 0.001
	UIScript.place(scrub, Vector2(0, 1), Vector2(130, -112), Vector2(640, 36))
	scrub.drag_started.connect(func(): scrubbing = true)
	scrub.drag_ended.connect(func(_c): scrubbing = false)
	scrub.value_changed.connect(_on_scrub)
	root.add_child(scrub)
	_back_button(root)

func _back_button(parent: Node) -> void:
	var b := _b("رجوع", Vector2(100, 52), func(): get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	UIScript.place(b, Vector2(0, 1), Vector2(16, -68), Vector2(100, 52))
	parent.add_child(b)

func _b(text: String, size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b

func _toggle_side() -> void:
	side = 1 - side
	side_b.text = SIDE_NAMES[side]
	_respawn()

func _cycle_kind() -> void:
	kind = KINDS[(KINDS.find(kind) + 1) % KINDS.size()]
	kind_b.text = KIND_NAMES[kind]
	_respawn()

func _respawn() -> void:
	var t := ap.current_animation_position
	_spawn()
	_play(anim_name)
	ap.seek(t, true)

func _cycle_speed() -> void:
	speed_i = (speed_i + 1) % SPEEDS.size()
	speed_b.text = "سرعة ×%s" % str(SPEEDS[speed_i])
	if not paused:
		ap.speed_scale = SPEEDS[speed_i]

func _toggle_pause() -> void:
	paused = not paused
	pause_b.text = "تشغيل" if paused else "إيقاف"
	ap.speed_scale = 0.0 if paused else SPEEDS[speed_i]

func _on_scrub(v: float) -> void:
	if not paused:
		_toggle_pause()
	var a := ap.get_animation("s/" + anim_name)
	ap.seek(v * a.length, true)

# ---------------------------------------------------------------- الصور الآلية

## لكل حركة: 4 لحظات × 4 زوايا (أمام، جنب، ورا، كاميرا اللعبة). الأسماء: <حركة>_<لحظة>_<زاوية>.png
func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var names: Array = Char.ANIMS.keys()
	var want := _arg("lab-anims")
	if want != "":
		names = Array(want.split(","))
	var views := [0, 1, 2, 4]
	for n in names:
		var a := ap.get_animation("s/" + n)
		for fi in 4:
			var t := a.length * (0.05 + 0.3 * fi)
			ap.play("s/" + n, 0.0)
			ap.seek(t, true)
			ap.speed_scale = 0.0
			Char.aim_gun(rig[0], rig[1], rig[2], rig[3])
			for vi in views:
				_view(vi)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%d_%d.png" % [dir, n, fi, vi])
	get_tree().quit()
