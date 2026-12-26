class_name DKQuestionMenu
extends Control
## Yolcunun iki yanında duran sorular. Belgeler masadayken belirir; sorulmuş soru soluk kalır. Yazıların dışında fareyi tutmaz.

signal asked(question: String)

const TOP := 43.0
const ROW := 19.0
const LEFT := 262.0            ## soldaki yazıların bittiği yer
const RIGHT := 412.0           ## sağdakilerin başladığı yer
const TICK := 16.0             ## yazıdan yolcuya uzanan çizgi
const FONT_SIZE := 10
const COLUMN := Vector2(18, 44)       ## belge eldeyken sorular solda tek sütundur
const COLUMN_ROW := 14.0

var questions: Array = []      ## {"id", "text"}
var shown := false
var open := true               ## false: sorular gizli
var aside := false             ## elde belge var
var done := {}                 ## bu yolcuya sorulanlar

var _fade := 0.0
var _hover := -1


func _ready() -> void:
	size = Vector2(640, 360)
	modulate.a = 0.0
	mouse_exited.connect(func() -> void: _hover = -1)


func reset() -> void:
	done.clear()


## Sorunun ekrandaki ortası; test ve öğretici için.
func row_center(index: int) -> Vector2:
	return _rect(index).get_center()


func _rows() -> int:
	return ceili(questions.size() / 2.0)


func _rect(index: int) -> Rect2:
	var wide := DKType.width(DKType.TEXT, tr(questions[index]["text"]), FONT_SIZE)
	if aside:
		return Rect2(COLUMN.x, COLUMN.y + COLUMN_ROW * index, wide, COLUMN_ROW)
	var y := TOP + ROW * (index % _rows())
	return Rect2(LEFT - wide if index < _rows() else RIGHT, y, wide, ROW)


func _at(point: Vector2) -> int:
	for i in questions.size():
		if _rect(i).grow_individual(6, 0, 6, 0).has_point(point):
			return i
	return -1


func _has_point(point: Vector2) -> bool:
	return shown and open and _at(point) >= 0


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0 if shown and open else 0.0, delta * 5.0)
	modulate.a = _fade
	visible = _fade > 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hover = _at(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _hover >= 0:
		done[questions[_hover]["id"]] = true
		asked.emit(questions[_hover]["id"])
		accept_event()


func _draw() -> void:
	for i in questions.size():
		var rect := _rect(i)
		var here := _hover == i
		var color := Color(1, 1, 1, 0.5 if done.has(questions[i]["id"]) and not here else 1.0)
		var at := Vector2(rect.position.x, rect.get_center().y + 3.5)
		draw_string_outline(DKType.TEXT, at + Vector2(0, 1), tr(questions[i]["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Color(0, 0, 0, 0.4 * color.a))
		draw_string(DKType.TEXT, at, tr(questions[i]["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		var y := rect.get_center().y
		var from := rect.end.x + 6.0 if aside or i < _rows() else rect.position.x - 6.0 - TICK
		if aside and not here:
			continue
		draw_line(Vector2(from, y), Vector2(from + TICK, y), color, 2.0 if here else 1.0, true)
