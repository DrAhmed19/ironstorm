extends Control
## القائمة الرئيسية: المعركة السريعة بثلاث صعوبات، والأطوار الجاية.

const D := preload("res://scripts/defs.gd")
const UIScript := preload("res://scripts/ui.gd")
const UpdaterScript := preload("res://scripts/updater.gd")

var diff_row: HBoxContainer
var pending := "skirmish"

func _ready() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		_start.call_deferred(1)
		return
	if "--test" in OS.get_cmdline_user_args():
		pending = "test"
		_start.call_deferred(1)
		return
	theme = UIScript.make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	var title := Label.new()
	title.text = "عاصفة الحديد"
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	title.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := Label.new()
	sub.text = "استراتيجية حرب: فرق، غطاء، نقاط سيطرة، وقواعد"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.75, 0.78, 0.8))
	sub.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(_gap(18))
	v.add_child(_btn("معركة سريعة", _choose.bind("skirmish")))
	diff_row = HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 10)
	diff_row.visible = false
	for i in D.DIFF.size():
		var b := Button.new()
		b.text = D.DIFF[i].name
		b.custom_minimum_size = Vector2(140, 64)
		b.pressed.connect(_start.bind(i))
		diff_row.add_child(b)
	v.add_child(diff_row)
	v.add_child(_btn("القصة: معركة بيجي", _choose.bind("baiji")))
	v.add_child(_btn("معركة تجربة (الجندي)", func(): pending = "test"; _start(1)))
	var surv := _btn("الصمود  (قريباً)", func(): pass)
	surv.disabled = true
	v.add_child(surv)
	var ver := Label.new()
	ver.text = "الإصدار " + str(ProjectSettings.get_setting("application/config/version"))
	ver.add_theme_font_size_override("font_size", 18)
	UIScript.place(ver, Vector2(0, 1), Vector2(16, -52), Vector2(200, 40))
	add_child(ver)
	add_child(UpdaterScript.new())

func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 76)
	b.pressed.connect(cb)
	return b

func _choose(mode: String) -> void:
	diff_row.visible = not diff_row.visible or pending != mode
	pending = mode

func _start(diff: int) -> void:
	D.difficulty = diff
	D.mode = pending
	# غطاء تحميل فوري حتى ما يبين المنيو معلّق
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.07, 0.06)
	bg.theme = load("res://scripts/ui.gd").make_theme()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := Label.new()
	l.text = "جاري تجهيز المعركة…"
	l.add_theme_font_size_override("font_size", 34)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bg.add_child(l)
	var cl := CanvasLayer.new(); cl.layer = 100; cl.add_child(bg); add_child(cl)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main.tscn")
