class_name DKQuestionMenu
extends Control
## Ekranın solundaki soru listesi. Belgeler masadayken başlığı belirir, başlığa tıklanınca sorular açılır. Sorulmuş soru soluk kalır.

signal asked(question: String)

const TOP := 150.0
const WIDTH := 150.0
const HEADER_HEIGHT := 26.0
const ROW := 21.0

var questions: Array = []      ## {"id", "text"}
var shown := false
var open := false
var done := {}                 ## bu yolcuya sorulanlar

var _slide := 0.0
var _unfold := 0.0
var _hover := -2               ## -1 başlık, 0 ve üstü soru


func _ready() -> void:
	mouse_exited.connect(func() -> void: _hover = -2)
	_layout()


func reset() -> void:
	done.clear()


## Sorunun ekrandaki ortası; test ve öğretici için.
func row_center(index: int) -> Vector2:
	return Vector2(WIDTH * 0.5, TOP + HEADER_HEIGHT + ROW * (index + 0.5))


func _process(delta: float) -> void:
	_slide = move_toward(_slide, 1.0 if shown else 0.0, delta * 6.0)
	_unfold = move_toward(_unfold, 1.0 if open else 0.0, delta * 6.0)
	_layout()
	queue_redraw()


func _layout() -> void:
	visible = _slide > 0.0
	size = Vector2(WIDTH, HEADER_HEIGHT + roundf((ROW * questions.size() + 3.0) * _unfold))
	position = Vector2(roundf(-WIDTH * (1.0 - _slide)), TOP)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hover = -1 if event.position.y < HEADER_HEIGHT else int((event.position.y - HEADER_HEIGHT) / ROW)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _hover == -1:
			open = not open
		elif open and _hover < questions.size():
			done[questions[_hover]["id"]] = true
			asked.emit(questions[_hover]["id"])
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DKStampMenu.PANEL_DARK)
	draw_rect(Rect2(0, 2, WIDTH - 2, HEADER_HEIGHT - 4), DKStampMenu.PANEL.lightened(0.12) if _hover == -1 else DKStampMenu.PANEL)
	draw_string(DKStampMenu.FONT, Vector2(0, HEADER_HEIGHT - 8), tr("SORULAR"), HORIZONTAL_ALIGNMENT_CENTER, WIDTH, 16, DKStampMenu.PAPER)
	for i in questions.size():
		var top := HEADER_HEIGHT + ROW * i
		if top + ROW > size.y:
			break
		if _hover == i:
			draw_rect(Rect2(0, top, WIDTH - 2, ROW), DKStampMenu.PANEL)
		var color := DKStampMenu.PAPER.darkened(0.4) if done.has(questions[i]["id"]) else DKStampMenu.PAPER
		draw_string(DKMenuStyle.SMALL, Vector2(8, top + 14), tr(questions[i]["text"]), HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12, 13, color)
	draw_rect(Rect2(WIDTH - 2, 0, 2, size.y), DKStampMenu.BRASS)
	draw_rect(Rect2(0, 0, WIDTH, 2), DKStampMenu.BRASS)
	draw_rect(Rect2(0, size.y - 2, WIDTH, 2), DKStampMenu.BRASS)
