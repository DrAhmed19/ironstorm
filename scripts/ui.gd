extends CanvasLayer
## الواجهة: الموارد، نقاط النصر، بناء فرقة، أزرار الفرق.

var game
var root: Control
var res_l: Label
var tk_l: Label
var bars := []
var build_b: Button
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

	build_b = Button.new()
	build_b.text = "فرقة جديدة\n" + str(int(game.COST))
	_place(build_b, Vector2(1, 1), Vector2(-226, -136), Vector2(210, 110))
	build_b.pressed.connect(func(): game.request_squad(0))
	root.add_child(build_b)
	prod_bar = ProgressBar.new()
	prod_bar.show_percentage = false
	prod_bar.max_value = game.PROD_TIME
	prod_bar.add_theme_stylebox_override("fill", _box(Color(1, 0.85, 0.3), 4))
	prod_bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.5), 4))
	_place(prod_bar, Vector2(1, 1), Vector2(-226, -20), Vector2(210, 10))
	root.add_child(prod_bar)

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
		b.custom_minimum_size = Vector2(110, 96)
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
		b.text = "فرقة %d\n%s" % [b.get_meta("n"), "●".repeat(sq.m.size())]
		var sel: bool = game.selected == sq
		b.modulate = Color(1.0, 0.92, 0.45) if sel else Color(1, 1, 1)

func blocks(pos: Vector2) -> bool:
	var list: Array = [build_b, restart] + sq_btns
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
	build_b.disabled = busy or game.mp[0] < game.COST or game.squad_count(0) >= game.MAX_SQUADS
	if hint_t > 0.0:
		hint_t -= delta
		hint.modulate.a = clampf(hint_t, 0.0, 1.0)
	upd_t -= delta
	if upd_t <= 0.0:
		upd_t = 0.25
		_update_btns()
