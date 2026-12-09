extends CanvasLayer
## الواجهة: الموارد، نقاط النصر، بناء فرقة، أزرار الفرق.

var game
var root: Control
var res_l: Label
var tk_l: Label
var bars := []
var build_bs := []
var nade_b: Button
var back_b: Button
var build_s := {}
var prod_bar: ProgressBar
var sq_box: HBoxContainer
var msg: Label
var restart: Button
var hint: Label
var hint_t := 9.0
var sq_btns := []
var upd_t := 0.0

func _box(c: Color, r := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _place(c: Control, anchor: Vector2, off: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + size.x
	c.offset_bottom = off.y + size.y

func setup(g) -> void:
	game = g
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var th := Theme.new()
	var fa: FontFile = load("res://fonts/ar.woff2")
	var fl: FontFile = load("res://fonts/latin.woff2")
	fa.fallbacks = [fl]
	th.default_font = fa
	th.default_font_size = 24
	th.set_stylebox("normal", "Button", _box(Color(0.08, 0.1, 0.12, 0.82)))
	th.set_stylebox("hover", "Button", _box(Color(0.14, 0.17, 0.2, 0.9)))
	th.set_stylebox("pressed", "Button", _box(Color(0.25, 0.3, 0.2, 0.95)))
	th.set_stylebox("disabled", "Button", _box(Color(0.08, 0.1, 0.12, 0.5)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	th.set_stylebox("normal", "Label", _box(Color(0.06, 0.08, 0.1, 0.7)))
	root.theme = th

	res_l = Label.new()
	_place(res_l, Vector2(0, 0), Vector2(16, 14), Vector2(250, 44))
	root.add_child(res_l)

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	_place(top, Vector2(0.5, 0), Vector2(-330, 14), Vector2(660, 44))
	root.add_child(top)
	for s in 2:
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(230, 22)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		pb.max_value = game.TICKETS
		var fill := _box(game.col[s], 6)
		var bg := _box(Color(0, 0, 0, 0.55), 6)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		if s == 1:
			pb.fill_mode = ProgressBar.FILL_END_TO_BEGIN
		bars.append(pb)
	tk_l = Label.new()
	tk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tk_l.custom_minimum_size = Vector2(150, 0)
	top.add_child(bars[0])
	top.add_child(tk_l)
	top.add_child(bars[1])

	for i in game.TYPES.size():
		var t: Dictionary = game.TYPES[i]
		var bb := Button.new()
		bb.text = "%s\n%d" % [t.name, t.cost]
		_place(bb, Vector2(1, 1), Vector2(-136 - (2 - i) * 128, -134), Vector2(120, 108))
		bb.pressed.connect(func(): game.request_squad(0, i))
		root.add_child(bb)
		build_bs.append(bb)
	nade_b = Button.new()
	_place(nade_b, Vector2(1, 1), Vector2(-136, -238), Vector2(120, 90))
	nade_b.pressed.connect(func(): game.throw_nade(game.selected))
	root.add_child(nade_b)
	back_b = Button.new()
	back_b.text = "انسحاب"
	_place(back_b, Vector2(1, 1), Vector2(-264, -238), Vector2(120, 90))
	back_b.pressed.connect(func(): game.retreat(game.selected))
	root.add_child(back_b)
	prod_bar = ProgressBar.new()
	prod_bar.show_percentage = false
	prod_bar.max_value = game.PROD_TIME
	prod_bar.add_theme_stylebox_override("fill", _box(Color(1, 0.85, 0.3), 4))
	prod_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.5), 4))
	_place(prod_bar, Vector2(1, 1), Vector2(-392, -20), Vector2(376, 10))
	root.add_child(prod_bar)

	var row := 0
	for key in game.BUILD:
		var d: Dictionary = game.BUILD[key]
		var sb := Button.new()
		sb.text = "%s\n%d" % [d.name, d.cost]
		sb.add_theme_font_size_override("font_size", 20)
		_place(sb, Vector2(1, 0), Vector2(-146, 76 + row * 94), Vector2(130, 84))
		sb.pressed.connect(func():
			game.place_mode = "" if game.place_mode == key else key
			if game.place_mode != "":
				note("اضغط على الأرض لتبني: " + d.name))
		root.add_child(sb)
		build_s[key] = sb
		row += 1

	sq_box = HBoxContainer.new()
	sq_box.add_theme_constant_override("separation", 10)
	_place(sq_box, Vector2(0, 1), Vector2(16, -116), Vector2(800, 100))
	sq_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sq_box)

	hint = Label.new()
	hint.text = "اسحب بإصبع لتحريك الكاميرا • إصبعين للتكبير والتدوير • اضغط فرقة ثم مكان لتحريكها"
	hint.add_theme_font_size_override("font_size", 19)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(hint, Vector2(0.5, 0), Vector2(-460, 70), Vector2(920, 36))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)

	msg = Label.new()
	msg.add_theme_font_size_override("font_size", 60)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(msg, Vector2(0.5, 0.5), Vector2(-300, -120), Vector2(600, 100))
	msg.visible = false
	root.add_child(msg)
	restart = Button.new()
	restart.text = "معركة جديدة"
	_place(restart, Vector2(0.5, 0.5), Vector2(-120, 10), Vector2(240, 80))
	restart.visible = false
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	root.add_child(restart)

func note(t: String) -> void:
	hint.text = t
	hint_t = 4.0

func refresh() -> void:
	if sq_box == null:
		return
	for b in sq_btns:
		b.queue_free()
	sq_btns.clear()
	var n := 0
	for sq in game.squads:
		if sq.side != 0:
			continue
		n += 1
		var b := Button.new()
		b.custom_minimum_size = Vector2(100, 96)
		b.add_theme_font_size_override("font_size", 20)
		b.set_meta("sq", sq)
		b.set_meta("n", n)
		b.pressed.connect(_on_sq.bind(sq))
		sq_box.add_child(b)
		sq_btns.append(b)
	_update_btns()

func _on_sq(sq) -> void:
	if game.selected == sq:
		game.focus(sq)
	else:
		game.select(sq)
		game.focus(sq)

func _update_btns() -> void:
	for b in sq_btns:
		var sq = b.get_meta("sq")
		var state := "انسحاب" if sq.retreat else ("مثبتة" if sq.sup >= 50.0 else "●".repeat(sq.m.size()))
		b.text = "%s %d\n%s" % [game.TYPES[sq.type].name, b.get_meta("n"), state]
		var sel: bool = game.selected == sq
		b.modulate = Color(1.0, 0.92, 0.45) if sel else Color(1, 1, 1)

func blocks(pos: Vector2) -> bool:
	var list: Array = [nade_b, back_b, restart] + build_bs + sq_btns + build_s.values()
	for c in list:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false

func end(win: bool) -> void:
	msg.text = "انتصرت!" if win else "خسرت المعركة"
	msg.visible = true
	restart.visible = true

func _process(delta: float) -> void:
	if game == null:
		return
	res_l.text = "الموارد: %d" % int(game.mp[0])
	tk_l.text = "%d  |  %d" % [maxi(0, int(game.tickets[0])), maxi(0, int(game.tickets[1]))]
	bars[0].value = game.tickets[0]
	bars[1].value = game.tickets[1]
	var busy: bool = game.prod[0] >= 0.0
	prod_bar.value = (game.PROD_TIME - game.prod[0]) if busy else 0.0
	for i in build_bs.size():
		build_bs[i].disabled = busy or (i > 0 and not game.has_barracks(0)) or game.mp[0] < game.TYPES[i].cost or game.squad_count(0) >= game.MAX_SQUADS
	for key in build_s:
		build_s[key].disabled = game.mp[0] < game.BUILD[key].cost
		build_s[key].modulate = Color(1.0, 0.92, 0.45) if game.place_mode == key else Color(1, 1, 1)
	var sel = game.selected
	back_b.visible = sel != null
	nade_b.visible = sel != null and game.TYPES[sel.type].nade
	if nade_b.visible:
		nade_b.disabled = game.nade_target(sel) == null
		nade_b.text = "قنبلة" if sel.nade_cd <= 0.0 else "قنبلة\n%d" % ceili(sel.nade_cd)
	if hint_t > 0.0:
		hint_t -= delta
		hint.modulate.a = clampf(hint_t, 0.0, 1.0)
	upd_t -= delta
	if upd_t <= 0.0:
		upd_t = 0.25
		_update_btns()
