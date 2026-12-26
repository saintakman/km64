class_name DKAimRing
extends Control
## Nişan: ortada küçük bir nokta. Kullanılabilir bir eşyaya gelince çevresinde ince bir halka çizilir, yanında eşyanın adı ve ne yapılacağı belirir.
## Halka eşyadan ayrılınca aynı yoldan silinir. Bavulda farenin ucunda da kullanılır (follow).

const RADIUS := 17.0
const LINE := 1.25
const DRAW_SECONDS := 0.4
const ERASE_SECONDS := 0.22
const NAME_SIZE := 14
const ACTION_SIZE := 11
const WHITE := Color(1, 1, 1)
const SHADE := Color(0, 0, 0, 0.55)
const ROOM := 8.0              ## ekran kenarına kalacak boşluk

var center := Vector2(320, 180)
var title := ""                ## halkanın yanındaki ad
var action := ""               ## adın altındaki eylem

var _want := false
var _grown := 0.0              ## 0 yalnızca nokta, 1 halka tamam
var _pulse := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(640, 360)


## İstem metni "Ad: eylem" ya da "Ad · eylem" biçimindedir. Boş metin halkayı siler.
func aim(text: String) -> void:
	_want = text != ""
	if not _want:
		return
	var parts := split(text)
	if parts[0] != title:
		if _grown > 0.6:
			_grown = 0.35          # bir eşyadan ötekine geçerken halka baştan değil, ortasından çizilir
		title = parts[0]
	action = parts[1]


## Tıklanınca halka bir an daralır.
func press() -> void:
	_pulse = 1.0


static func split(text: String) -> PackedStringArray:
	var clean := text.replace("\n", " · ")
	for key in ["Sol tık: ", "Left click: ", "Linksklick: "]:      # tıklanacağı halkadan belli
		if clean.begins_with(key):
			clean = clean.trim_prefix(key)
			clean = clean.left(1).to_upper() + clean.substr(1)
	var dot := clean.find(" · ")
	var colon := clean.find(": ")
	if colon >= 0 and (dot < 0 or colon < dot):
		return [clean.left(colon), clean.substr(colon + 2)]
	if dot >= 0:
		return [clean.left(dot), clean.substr(dot + 3)]
	return [clean, ""]


func is_open() -> bool:
	return _grown >= 1.0


func _process(delta: float) -> void:
	_grown = move_toward(_grown, 1.0 if _want else 0.0, delta / (DRAW_SECONDS if _want else ERASE_SECONDS))
	_pulse = move_toward(_pulse, 0.0, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	draw_circle(center, 2.4, SHADE, true, -1.0, true)
	draw_circle(center, 1.5, WHITE, true, -1.0, true)
	if _grown <= 0.0:
		return
	var eased := 1.0 - pow(1.0 - _grown, 3.0)
	var radius := RADIUS * (1.0 - 0.16 * sin(_pulse * PI))
	var from := -PI * 0.5
	for pass_index in 2:
		var color := SHADE if pass_index == 0 else WHITE
		draw_arc(center, radius, from, from + TAU * eased, 48, color, LINE + (1.4 if pass_index == 0 else 0.0), true)
	# Çizgi ve yazı halkanın ikinci yarısında gelir
	var late := clampf((_grown - 0.45) / 0.55, 0.0, 1.0)
	if late <= 0.0:
		return
	late = 1.0 - pow(1.0 - late, 2.0)
	var wide := maxf(DKType.width(DKType.TEXT, title, NAME_SIZE), DKType.width(DKType.TEXT, action, ACTION_SIZE))
	var side := 1.0 if center.x + 44.0 + wide < 640.0 - ROOM or center.x < 320.0 else -1.0
	var start := center + Vector2(side * (radius + 1.0), 0)
	var stop := start + Vector2(side * 21.0 * late, 0)
	draw_line(start, stop, SHADE, LINE + 1.4)
	draw_line(start, stop, WHITE, LINE, true)
	var room := (640.0 - ROOM - center.x if side > 0.0 else center.x - ROOM) - 44.0
	var x := center.x + side * (44.0 - 5.0 * (1.0 - late))
	_words(title, x, center.y + (5.0 if action == "" else 1.0), side, room, NAME_SIZE, late)
	if action != "":
		_words(action, x, center.y + 14.0, side, room, ACTION_SIZE, late * 0.85)


func _words(text: String, x: float, y: float, side: float, room: float, font_size: int, alpha: float) -> void:
	var align := HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT
	var at := Vector2(x if side > 0.0 else x - room, y)
	draw_multiline_string_outline(DKType.TEXT, at, text, align, room, font_size, 3, 6, Color(0, 0, 0, 0.5 * alpha))
	draw_multiline_string(DKType.TEXT, at, text, align, room, font_size, 3, Color(1, 1, 1, alpha))
