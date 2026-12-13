extends CanvasLayer
## التحديث من داخل اللعبة: يفحص آخر إصدار على GitHub، ينزّله ويعرض التفاصيل، ثم يثبّته.

const API := "https://api.github.com/repos/DrAhmed19/ironstorm/releases/latest"
const APK := "user://update.apk"

var check: HTTPRequest
var dl: HTTPRequest
var info := {}
var title: Label
var details: Label
var notes: Label
var status: Label
var bar: ProgressBar
var go_b: Button
var later_b: Button
var web_b: Button
var busy := false
var ready_apk := false
var last_bytes := 0
var speed := 0.0
var spd_t := 0.0

static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split(".")
	var y := b.trim_prefix("v").split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false

static func mb(n: float) -> String:
	return "%.1f" % (n / 1048576.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	visible = false
	# نسخة المختبر تنزل يدوي من صفحة lab، فما تفحص التحديثات
	if OS.has_feature("lab"):
		return
	check = HTTPRequest.new()
	check.timeout = 15.0
	add_child(check)
	check.request_completed.connect(_on_check)
	check.request(API, ["User-Agent: ironstorm", "Accept: application/vnd.github+json"])

func _on_check(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if not j is Dictionary:
		return
	var current: String = ProjectSettings.get_setting("application/config/version")
	var ver: String = str(j.get("tag_name", "")).trim_prefix("v")
	if not newer(ver, current):
		DirAccess.remove_absolute(APK)
		return
	var want := "ironstorm.apk" if OS.get_name() == "Android" else "ironstorm.exe"
	for a in j.get("assets", []):
		if a.name == want:
			info = {"ver": ver, "cur": current, "url": a.browser_download_url, "size": int(a.size),
				"date": str(j.get("published_at", "")).left(10), "notes": str(j.get("body", ""))}
	if info.is_empty():
		return
	_build()
	visible = true
	get_tree().paused = true

func _label(box: Control, text: String, size: int, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l

func _button(box: Control, text: String, c: Color, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 64)
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(14)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(f)
	box.add_child(b)
	return b

func _build() -> void:
	var th := Theme.new()
	var fa: FontFile = load("res://fonts/ar.woff2")
	fa.fallbacks = [load("res://fonts/latin.woff2")]
	th.default_font = fa
	th.default_font_size = 22
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.theme = th
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.12, 0.14, 0.98)
	ps.set_corner_radius_all(22)
	ps.set_content_margin_all(26)
	ps.border_color = Color(1.0, 0.82, 0.3)
	ps.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 0)
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	title = _label(v, "تحديث جديد متوفر", 34, Color(1.0, 0.85, 0.35))
	details = _label(v, "الإصدار الحالي: %s    الإصدار الجديد: %s\nالحجم: %s ميغا    التاريخ: %s" % [info.cur, info.ver, mb(info.size), info.date], 21)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(620, 150)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	notes = _label(sc, info.notes, 20, Color(0.82, 0.86, 0.9))
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 30)
	bar.max_value = info.size
	bar.visible = false
	v.add_child(bar)
	status = _label(v, "", 20)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	later_b = _button(h, "لاحقاً", Color(0.25, 0.28, 0.32), _close)
	web_b = _button(h, "من المتصفح", Color(0.2, 0.35, 0.55), func(): OS.shell_open(info.url))
	web_b.visible = OS.get_name() != "Android"
	go_b = _button(h, "تحديث الآن", Color(0.22, 0.5, 0.25), _on_go)

func _close() -> void:
	if busy:
		dl.cancel_request()
		busy = false
	visible = false
	get_tree().paused = false

func _on_go() -> void:
	if OS.get_name() != "Android":
		OS.shell_open(info.url)
		return
	if ready_apk:
		_install()
		return
	dl = HTTPRequest.new()
	dl.download_file = APK
	dl.download_chunk_size = 262144
	add_child(dl)
	dl.request_completed.connect(_on_done)
	if dl.request(info.url, ["User-Agent: ironstorm"]) != OK:
		_fail()
		return
	busy = true
	last_bytes = 0
	speed = 0.0
	spd_t = 0.0
	bar.visible = true
	bar.value = 0
	go_b.disabled = true
	go_b.text = "جاري التحميل..."
	later_b.text = "إلغاء"

func _process(delta: float) -> void:
	if not busy:
		return
	var got := dl.get_downloaded_bytes()
	spd_t += delta
	if spd_t >= 0.5:
		var now := (got - last_bytes) / spd_t
		speed = now if speed == 0.0 else lerpf(speed, now, 0.4)
		last_bytes = got
		spd_t = 0.0
	bar.value = got
	var left := "—"
	if speed > 1024.0:
		left = "%d ثانية" % ceili((info.size - got) / speed)
	status.text = "%s من %s ميغا    السرعة: %s ميغا/ثا    المتبقي: %s" % [mb(got), mb(info.size), mb(speed), left]

func _on_done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	busy = false
	dl.queue_free()
	var f := FileAccess.open(APK, FileAccess.READ)
	var size := f.get_length() if f else 0
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size != info.size:
		_fail()
		return
	f.close()
	ready_apk = true
	bar.value = info.size
	status.text = "اكتمل التحميل. اضغط تثبيت، وإذا طلب الأندرويد السماح فوافق وارجع اضغط تثبيت."
	go_b.disabled = false
	go_b.text = "تثبيت"
	later_b.text = "لاحقاً"
	web_b.visible = true
	_install()

func _fail() -> void:
	busy = false
	status.text = "فشل التحميل. تأكد من الإنترنت وجرّب مرة ثانية."
	go_b.disabled = false
	go_b.text = "إعادة المحاولة"
	later_b.text = "لاحقاً"
	web_b.visible = true

func _install() -> void:
	if not Engine.has_singleton("AndroidRuntime"):
		OS.shell_open(info.url)
		return
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	var Intent = JavaClassWrapper.wrap("android.content.Intent")
	var Uri = JavaClassWrapper.wrap("android.net.Uri")
	# user:// هو مجلد files الخاص بالتطبيق، ومزوّد الملفات مالت Godot يسمّيه filesRoot
	var uri = Uri.parse("content://%s.fileprovider/filesRoot/update.apk" % activity.getPackageName())
	var intent = Intent.Intent()
	intent.setAction("android.intent.action.VIEW")
	intent.setDataAndType(uri, "application/vnd.android.package-archive")
	intent.addFlags(0x10000001)
	activity.startActivity(intent)
