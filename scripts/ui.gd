extends CanvasLayer

## أسماء القوات حسب السكن
const FACTION := {"golden": "الذهبية", "swat": "سوات", "police": "الاتحادية", "pmf": "الحشد", "army": "الجيش", "erd": "الرد السريع", "commando": "المغاوير", "peshmerga": "البيشمركة", "border": "الحدود"}
## الواجهة: الموارد، نقاط النصر، الإنتاج، البناء، بطاقات الفرق، الإيقاف، ونهاية المعركة.

const D := preload("res://scripts/defs.gd")

var game
var root: Control
var res_l: Label
var tk_l: Label
var bars := []
var prod_btns := []
var prod_bar: ProgressBar
var build_b: Button
var build_box: VBoxContainer
var build_btns := {}
var nade_b: Button
var back_b: Button
var out_b: Button
var place_box: HBoxContainer
var place_l: Label
var cards_box: HBoxContainer
var cards := []
var hint: Label
var hint_t := 10.0
var overlay: ColorRect
var ov_title: Label
var resume_b: Button
var clickables := []
var obj_l: Label
var top_box: Control
var brief: ColorRect
var ov_why: Label
var upd_t := 0.0

static func box(c: Color, r := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func make_theme() -> Theme:
	var th := Theme.new()
	var fa: FontFile = load("res://fonts/ar.woff2")
	var fl: FontFile = load("res://fonts/latin.woff2")
	fa.fallbacks = [fl]
	th.default_font = fa
	th.default_font_size = 22
	th.set_stylebox("normal", "Button", box(Color(0.08, 0.1, 0.12, 0.85)))
	th.set_stylebox("hover", "Button", box(Color(0.14, 0.17, 0.2, 0.9)))
	th.set_stylebox("pressed", "Button", box(Color(0.25, 0.3, 0.2, 0.95)))
	th.set_stylebox("disabled", "Button", box(Color(0.08, 0.1, 0.12, 0.5)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	th.set_stylebox("normal", "Label", box(Color(0.06, 0.08, 0.1, 0.72)))
	return th

static func place(c: Control, anchor: Vector2, off: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + size.x
	c.offset_bottom = off.y + size.y

func _btn(text: String, size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.pressed.connect(cb)
	clickables.append(b)
	return b

func _at(c: Control, anchor: Vector2, off: Vector2, size: Vector2) -> void:
	place(c, anchor, off, size)
	root.add_child(c)

func _bar(c: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.add_theme_stylebox_override("fill", box(c, 4))
	pb.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.55), 4))
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pb

func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)

	res_l = Label.new()
	res_l.add_theme_font_size_override("font_size", 20)
	_at(res_l, Vector2(0, 0), Vector2(16, 12), Vector2(300, 48))

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	for s in 2:
		var pb := _bar(game.col[s])
		pb.custom_minimum_size = Vector2(190, 22)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.max_value = D.TICKETS
		if s == 1:
			pb.fill_mode = ProgressBar.FILL_END_TO_BEGIN
		bars.append(pb)
	tk_l = Label.new()
	tk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tk_l.custom_minimum_size = Vector2(130, 0)
	top.add_child(bars[0])
	top.add_child(tk_l)
	top.add_child(bars[1])
	_at(top, Vector2(0.5, 0), Vector2(-270, 12), Vector2(540, 48))
	top_box = top
	obj_l = Label.new()
	obj_l.add_theme_font_size_override("font_size", 19)
	obj_l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	obj_l.visible = false
	_at(obj_l, Vector2(0, 0), Vector2(16, 66), Vector2(430, 44))

	_at(_btn("II", Vector2(64, 52), _pause), Vector2(1, 0), Vector2(-80, 10), Vector2(64, 52))
	build_b = _btn("بناء", Vector2(134, 60), _toggle_build)
	_at(build_b, Vector2(1, 0), Vector2(-150, 74), Vector2(134, 60))
	build_box = VBoxContainer.new()
	build_box.add_theme_constant_override("separation", 8)
	build_box.visible = false
	for key in D.BUILD:
		var d: Dictionary = D.BUILD[key]
		var cost := str(d.mp) + (" + %d ذخ" % d.mun if d.mun > 0 else "")
		var b := _btn("", Vector2(134, 74), _on_build.bind(key))
		b.set_meta("cost", cost)
		b.add_theme_font_size_override("font_size", 18)
		build_box.add_child(b)
		build_btns[key] = b
	_at(build_box, Vector2(1, 0), Vector2(-150, 140), Vector2(134, 320))

	var n := D.SQUADS.size()
	for i in n:
		var d: Dictionary = D.SQUADS[i]
		var b := _btn("", Vector2(108, 84), _produce.bind(i))
		b.add_theme_font_size_override("font_size", 16)
		# صفّين من 4: المشاة فوگ، الآليات والقناص جوه
		_at(b, Vector2(1, 1), Vector2(-124 - (3 - i % 4) * 114, -214 + (i / 4) * 92), Vector2(108, 84))
		prod_btns.append(b)
	prod_bar = _bar(Color(1, 0.85, 0.3))
	prod_bar.max_value = D.PROD_TIME
	_at(prod_bar, Vector2(1, 1), Vector2(-124 - 3 * 114, -24), Vector2(4 * 114 - 6, 10))

	nade_b = _btn("", Vector2(120, 84), _nade)
	nade_b.add_theme_font_size_override("font_size", 19)
	_at(nade_b, Vector2(0, 1), Vector2(16, -214), Vector2(120, 84))
	back_b = _btn("انسحاب", Vector2(120, 84), _retreat)
	_at(back_b, Vector2(0, 1), Vector2(144, -214), Vector2(120, 84))
	out_b = _btn("اطلع من\nالبناية", Vector2(120, 84), _exit_house)
	out_b.add_theme_font_size_override("font_size", 19)
	_at(out_b, Vector2(0, 1), Vector2(272, -214), Vector2(120, 84))

	cards_box = HBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 8)
	cards_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(cards_box, Vector2(0, 1), Vector2(16, -120), Vector2(680, 104))

	place_l = Label.new()
	place_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place_l.add_theme_font_size_override("font_size", 20)
	place_l.visible = false
	_at(place_l, Vector2(0.5, 1), Vector2(-330, -190), Vector2(660, 46))
	place_box = HBoxContainer.new()
	place_box.alignment = BoxContainer.ALIGNMENT_CENTER
	place_box.add_theme_constant_override("separation", 16)
	place_box.add_child(_btn("تأكيد", Vector2(170, 76), func(): game.player.confirm_place()))
	place_box.add_child(_btn("إلغاء", Vector2(170, 76), func(): game.player.cancel_place()))
	place_box.visible = false
	_at(place_box, Vector2(0.5, 1), Vector2(-180, -132), Vector2(360, 76))

	hint = Label.new()
	hint.text = "اسحب لتحريك الكاميرا • إصبعين للتكبير والتدوير • اضغط فرقة ثم مكان أو بناية تتحصن بيها\nالدائرة الخضراء غطاء ثقيل، الصفراء خفيف، البيضاء مكشوف"
	hint.add_theme_font_size_override("font_size", 18)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(hint, Vector2(0.5, 0), Vector2(-430, 70), Vector2(860, 66))

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	root.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	ov_title = Label.new()
	ov_title.add_theme_font_size_override("font_size", 56)
	ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ov_title)
	ov_why = Label.new()
	ov_why.add_theme_font_size_override("font_size", 22)
	ov_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_why.visible = false
	v.add_child(ov_why)
	resume_b = _btn("استمرار", Vector2(320, 76), _resume)
	v.add_child(resume_b)
	v.add_child(_btn("معركة جديدة", Vector2(320, 76), _restart))
	v.add_child(_btn("القائمة الرئيسية", Vector2(320, 76), _menu))

func note(t: String) -> void:
	hint.text = t
	hint_t = 4.0

func show_place(kind: String) -> void:
	var on := kind != ""
	place_box.visible = on
	place_l.visible = on
	if on:
		place_l.text = "اضغط على الأرض لتحديد مكان %s، بعدين اضغط تأكيد" % D.BUILD[kind].name

func _toggle_build() -> void:
	build_box.visible = not build_box.visible

func _on_build(key: String) -> void:
	build_box.visible = false
	game.player.start_place(key)

func _produce(i: int) -> void:
	if not game.request_squad(0, i):
		var d: Dictionary = D.SQUADS[i]
		if d.needs != "" and not game.has_struct(0, d.needs):
			note("ابنِ %s أول حتى تطلّع %s" % [D.BUILD[d.needs].name, d.name])
		elif game.mun[0] < d.mun:
			note("الذخيرة ما تكفي لـ" + d.name)
		elif game.squad_count(0) >= D.MAX_SQUADS:
			note("وصلت الحد: %d فرق" % D.MAX_SQUADS)

func _nade() -> void:
	if game.selected != null and not game.selected.throw_nade():
		note("ماكو عدو قريب تشوفه، أو الذخيرة ما تكفي")

func _exit_house() -> void:
	if game.selected != null and game.selected.house != null:
		var sq = game.selected
		var h = sq.house
		sq.exit_house()
		sq.move_to(h.door + (h.door - h.pos).normalized() * 3.0)

func _retreat() -> void:
	if game.selected != null:
		game.selected.retreat()

func _on_card(sq) -> void:
	if game.selected != sq:
		game.select(sq)
	game.focus(sq)

func refresh() -> void:
	if cards_box == null:
		return
	for c in cards:
		clickables.erase(c)
		c.queue_free()
	cards.clear()
	var n := 0
	for sq in game.squads:
		if sq.side != 0:
			continue
		n += 1
		var b := _btn("", Vector2(104, 104), _on_card.bind(sq))
		b.add_theme_font_size_override("font_size", 16)
		b.set_meta("sq", sq)
		b.set_meta("n", n)
		var hb := _bar(Color(0.35, 0.85, 0.4))
		hb.max_value = 1.0
		hb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		hb.offset_left = 10
		hb.offset_right = -10
		hb.offset_top = -11
		hb.offset_bottom = -5
		b.add_child(hb)
		b.set_meta("hb", hb)
		cards_box.add_child(b)
		cards.append(b)
	_update_cards()

func _update_cards() -> void:
	for b in cards:
		var sq = b.get_meta("sq")
		var body: String = "آلية" if sq.def.vehicle else "●".repeat(sq.members.size())
		b.text = "%s %d\n%s\n%s" % [FACTION.get(sq.skin, sq.def.name), b.get_meta("n"), body, sq.state_text()]
		b.get_meta("hb").value = sq.health()
		b.modulate = Color(1.0, 0.92, 0.45) if game.selected == sq else Color(1, 1, 1)

func blocks(pos: Vector2) -> bool:
	if overlay.visible or brief != null:
		return true
	for c in clickables:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false

func _pause() -> void:
	if game.game_over:
		return
	ov_title.text = "متوقفة"
	resume_b.visible = true
	overlay.visible = true
	get_tree().paused = true

func _resume() -> void:
	overlay.visible = false
	get_tree().paused = false

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func set_objective(t: String) -> void:
	obj_l.text = t
	obj_l.visible = true
	top_box.visible = false
	hint.offset_top = 116
	hint.offset_bottom = 182

## شاشة الإيجاز قبل المهمة: العنوان، القصة، والأهداف. اللعبة واگفة لحد ما تضغط ابدأ.
func briefing(title: String, text: String, stages: Array) -> void:
	brief = ColorRect.new()
	brief.color = Color(0.03, 0.04, 0.05, 0.94)
	brief.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(brief)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	brief.add_child(center)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(760, 0)
	v.add_theme_constant_override("separation", 12)
	center.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 44)
	t.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	t.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var body := Label.new()
	body.text = text + "\n\nالأهداف:\n" + "\n".join(stages.map(func(s): return "• " + s))
	body.add_theme_font_size_override("font_size", 19)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# النص يتمرر إذا الشاشة صغيرة، وزر البدء يبقى ظاهر دائماً
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(body)
	v.add_child(sc)
	var go := _btn("ابدأ المهمة", Vector2(300, 76), _start_mission)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(go)
	get_tree().paused = true

func _start_mission() -> void:
	brief.queue_free()
	brief = null
	get_tree().paused = false

func end(win: bool, why := "") -> void:
	ov_title.text = ("انتصرت! تحرر المصفى" if game.mission != null else "انتصرت!") if win else "خسرت المعركة"
	ov_why.text = why
	ov_why.visible = why != ""
	resume_b.visible = false
	overlay.visible = true

func _process(delta: float) -> void:
	if game == null:
		return
	res_l.text = "رجال %d     ذخيرة %d" % [int(game.mp[0]), int(game.mun[0])]
	tk_l.text = "%d  |  %d" % [maxi(0, int(game.tickets[0])), maxi(0, int(game.tickets[1]))]
	bars[0].value = game.tickets[0]
	bars[1].value = game.tickets[1]
	var busy: bool = game.prod[0] >= 0.0
	prod_bar.value = (D.PROD_TIME - game.prod[0]) if busy else 0.0
	for i in prod_btns.size():
		var d: Dictionary = D.SQUADS[i]
		var locked: bool = d.needs != "" and not game.has_struct(0, d.needs)
		var cost: String = str(d.cost) + (" + %d ذخ" % d.mun if d.mun > 0 else "")
		var need_name: String = ("معمل" if d.needs == "factory" else D.BUILD[d.needs].name) if d.needs != "" else ""
		prod_btns[i].text = "%s\n%s" % [d.name, "يحتاج " + need_name if locked else cost]
		prod_btns[i].disabled = not game.can_request(0, i)
	for key in build_btns:
		var d: Dictionary = D.BUILD[key]
		var locked_b: bool = d.has("needs") and not game.has_struct(0, d.needs)
		build_btns[key].text = "%s\n%s" % [d.name, "يحتاج ثكنة" if locked_b else build_btns[key].get_meta("cost")]
		build_btns[key].disabled = locked_b or game.mp[0] < d.mp or game.mun[0] < d.mun
	var sel = game.selected
	back_b.visible = sel != null
	out_b.visible = sel != null and sel.house != null
	nade_b.visible = sel != null and sel.def.nade
	if nade_b.visible:
		nade_b.disabled = sel.nade_target() == null
		nade_b.text = "قنبلة\n%d ذخ" % D.NADE.mun if sel.nade_cd <= 0.0 else "قنبلة\n%d ث" % ceili(sel.nade_cd)
	if hint_t > 0.0:
		hint_t -= delta
		hint.modulate.a = clampf(hint_t, 0.0, 1.0)
	upd_t -= delta
	if upd_t <= 0.0:
		upd_t = 0.25
		_update_cards()
