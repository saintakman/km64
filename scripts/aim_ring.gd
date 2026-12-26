class_name DKAimRing
extends Control
## Nişan: ortada yarı saydam küçük bir nokta. Kullanılabilir bir eşyaya gelince nokta biraz belirginleşir, yanında eşyanın adı ve ne yapılacağı belirir.
## Bavulda farenin ucunda da kullanılır (follow).

const DOT := 1.1
const REST_ALPHA := 0.32         ## boşta nokta zor seçilir
const AIM_ALPHA := 0.7
const GAP := 11.0                ## noktayla yazının arası
const DRAW_SECONDS := 0.22
const ERASE_SECONDS := 0.22
const NAME_SIZE := 10
const ACTION_SIZE := 8
const WHITE := Color(1, 1, 1)
const ROOM := 8.0              ## ekran kenarına kalacak boşluk

var center := Vector2(320, 180)
var title := ""                ## noktanın yanındaki ad
var action := ""               ## adın altındaki eylem

var _want := false
var _grown := 0.0              ## 0 yalnızca nokta, 1 yazı tamam
var _pulse := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(640, 360)


## İstem metni "Ad: eylem" ya da "Ad · eylem" biçimindedir. Boş metin yazıyı siler.
func aim(text: String) -> void:
	_want = text != ""
	if not _want:
		return
	var parts := split(text)
	if parts[0] != title:
		if _grown > 0.6:
			_grown = 0.35          # bir eşyadan ötekine geçerken yazı baştan belirmez
		title = parts[0]
	action = parts[1]


## Tıklanınca nokta bir an büyür.
func press() -> void:
	_pulse = 1.0


static func split(text: String) -> PackedStringArray:
	var clean := text.replace("\n", " · ")
	for key in ["Sol tık: ", "Left click: ", "Linksklick: "]:      # tıklanacağı noktadan belli
		if clean.begins_with(key):
			clean = clean.trim_prefix(key)
			clean = clean.left(1).to_upper() + clean.substr(1)
	var dot := clean.find(" · ")
	var head := clean.left(dot) if dot >= 0 else clean
	var colon := head.rfind(": ")          # adın içinde de iki nokta olabilir, eylem sonuncudan sonradır
	if colon >= 0:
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
	var eased := 1.0 - pow(1.0 - _grown, 3.0)
	var radius := DOT * (1.0 + 0.35 * eased + 0.6 * sin(_pulse * PI))
	draw_circle(center, radius + 0.5, Color(0, 0, 0, 0.22), true, -1.0, true)
	draw_circle(center, radius, Color(WHITE, lerpf(REST_ALPHA, AIM_ALPHA, eased)), true, -1.0, true)
	if _grown <= 0.0:
		return
	var wide := maxf(DKType.width(DKType.TEXT, title, NAME_SIZE), DKType.width(DKType.TEXT, action, ACTION_SIZE))
	var side := 1.0 if center.x + GAP + wide < 640.0 - ROOM or center.x < 320.0 else -1.0
	var room := (640.0 - ROOM - center.x if side > 0.0 else center.x - ROOM) - GAP
	var x := center.x + side * (GAP - 3.0 * (1.0 - eased))
	_words(title, x, center.y + (3.5 if action == "" else 1.0), side, room, NAME_SIZE, eased * 0.92)
	if action != "":
		_words(action, x, center.y + 10.5, side, room, ACTION_SIZE, eased * 0.75)


func _words(text: String, x: float, y: float, side: float, room: float, font_size: int, alpha: float) -> void:
	var align := HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT
	var at := Vector2(x if side > 0.0 else x - room, y)
	draw_multiline_string_outline(DKType.TEXT, at, text, align, room, font_size, 3, 4, Color(0, 0, 0, 0.5 * alpha))
	draw_multiline_string(DKType.TEXT, at, text, align, room, font_size, 3, Color(1, 1, 1, alpha))
