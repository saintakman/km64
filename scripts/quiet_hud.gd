class_name DKQuietHud
extends Control
## Oyunun sessiz bilgi katmanı: solda yalnızca saat durur. Gün, para, sıradaki iş ve tuşlar Tab ile açılır;
## para ya da iş değişince ilgili satır birkaç saniye kendiliğinden görünür. Sürerken hız ve hat çizgisi eklenir.
##   hud.refresh(delta, {"clock", "rest", "goal", "money", "drive", ...})   # her karede

const EDGE := 18.0
const PEEK_MONEY := 5.0
const PEEK_GOAL := 9.0
const LINE_X := Vector2(230, 410)     ## hat çizgisinin uçları
const LINE_Y := 17.0

var open := false                 ## Tab ile açık mı

var _clock: Label
var _hint: Label
var _rest: Label
var _goal: Label
var _cash: Label
var _speed: Label
var _lever: Label
var _limit: Label
var _from: Label
var _to: Label
var _track := Control.new()
var _part := 0.0
var _money := -1
var _peek_money := 0.0
var _peek_goal := 0.0


func _init() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_fade_rect(Rect2(0, 0, 640, 58), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0))
	_fade_rect(Rect2(0, 296, 640, 64), Color(0, 0, 0, 0), Color(0, 0, 0, 0.38))
	_clock = DKMenuStyle.words(self, "", Rect2(EDGE, 8, 120, 20), 16)
	_hint = DKMenuStyle.words(self, "Tab: gün, para, tuşlar", Rect2(EDGE, 28, 200, 11), 8, HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.SOFT)
	_rest = DKMenuStyle.words(self, "", Rect2(EDGE, 28, 400, 12), 9)
	_goal = DKMenuStyle.words(self, "", Rect2(EDGE, 40, 460, 12), 9)
	_cash = DKMenuStyle.words(self, "", Rect2(498, 9, 120, 16), 12, HORIZONTAL_ALIGNMENT_RIGHT)
	_speed = DKMenuStyle.words(self, "", Rect2(498, 27, 120, 26), 21, HORIZONTAL_ALIGNMENT_RIGHT)
	_lever = DKMenuStyle.words(self, "", Rect2(438, 52, 180, 12), 9, HORIZONTAL_ALIGNMENT_RIGHT)
	_limit = DKMenuStyle.words(self, "", Rect2(438, 64, 180, 12), 9, HORIZONTAL_ALIGNMENT_RIGHT, DKMenuStyle.ROSE)
	_track.size = size
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	add_child(_track)
	_from = DKMenuStyle.words(_track, "", Rect2(LINE_X.x, 21, 118, 11), 8)
	_to = DKMenuStyle.words(_track, "", Rect2(LINE_X.y - 170, 21, 170, 11), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	for part in [_clock, _rest, _cash, _speed, _lever, _limit, _from, _to, _goal]:
		part.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for part in [_rest, _goal, _cash]:
		part.modulate.a = 0.0


## state: clock, rest, goal, money (yoksa -1), drive; sürerken speed, lever, limit, from, to, part (0..1).
func refresh(delta: float, state: Dictionary) -> void:
	_clock.text = state["clock"]
	_rest.text = state["rest"]
	if state["goal"] != _goal.text and state["goal"] != "":
		_peek_goal = PEEK_GOAL
	if state["goal"] != "":
		_goal.text = state["goal"]
	var money: int = state["money"]
	if money != _money:
		if _money >= 0 and money >= 0:
			_peek_money = PEEK_MONEY
		_money = money
	_cash.text = "%d R" % money
	_peek_goal -= delta
	_peek_money -= delta
	_fade(_hint, not open, delta)
	_fade(_rest, open, delta)
	_fade(_goal, state["goal"] != "" and (open or _peek_goal > 0.0), delta)
	_fade(_cash, money >= 0 and (open or _peek_money > 0.0), delta)
	var drive: bool = state["drive"]
	for part in [_speed, _lever, _limit]:
		_fade(part, drive, delta)
	_fade(_track, drive and state.get("to", "") != "", delta)
	if drive:
		_speed.text = str(state["speed"])
		_lever.text = state["lever"]
		_limit.text = state["limit"]
		_from.text = state["from"]
		if state["to"] != "":
			_to.text = state["to"]
		_part = state["part"]
		_track.queue_redraw()


func _fade(part: Control, shown: bool, delta: float) -> void:
	part.modulate.a = move_toward(part.modulate.a, 1.0 if shown else 0.0, delta * 4.0)


func _draw_track() -> void:
	_track.draw_line(Vector2(LINE_X.x, LINE_Y), Vector2(LINE_X.y, LINE_Y), Color.WHITE, 1.0, true)
	for x in [LINE_X.x, LINE_X.y]:
		_track.draw_circle(Vector2(x, LINE_Y), 2.0, Color.WHITE, true, -1.0, true)
	var at := Vector2(lerpf(LINE_X.x, LINE_X.y, _part), LINE_Y)
	_track.draw_circle(at, 4.0, Color(1, 1, 1, 0.35), true, -1.0, true)
	_track.draw_circle(at, 2.4, Color.WHITE, true, -1.0, true)


func _fade_rect(rect: Rect2, top: Color, bottom: Color) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, top)
	gradient.set_color(1, bottom)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 64
	var out := TextureRect.new()
	out.texture = texture
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.position = rect.position
	out.size = rect.size
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(out)
