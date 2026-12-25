class_name DKStampMenu
extends Control
## Ekranın sağındaki damga menüsü. Belge ele alınınca başlığı belirir, başlığa tıklanınca ONAY ve RED kaşeleri açılır.
## Yalnızca seçimi bildirir, kaşeyi ele alan ve basan DKDoorDesk'tir.

signal stamp_chosen(decision: String)

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const FONT_SIZE := 16
const WIDTH := 92.0
const HEADER_HEIGHT := 26.0
const SLOT_HEIGHT := 78.0
const TOP := 0.36              ## ekran yüksekliğine oran
const ORDER := ["approve", "reject"]
const PANEL := Color8(62, 44, 31)
const PANEL_DARK := Color8(38, 27, 20)
const BRASS := Color8(176, 136, 66)
const PAPER := Color8(226, 212, 178)
const WOOD := Color8(134, 84, 46)

var shown := false             ## başlık görünsün mü
var open := false
var empty_slot := ""           ## eldeki kaşenin yeri boş çizilir

var _slide := 0.0              ## 0 ekran dışında, 1 yerinde
var _unfold := 0.0             ## 0 kapalı, 1 açık
var _hover := ""


func _ready() -> void:
	mouse_exited.connect(func() -> void: _hover = "")
	_layout()


func close() -> void:
	open = false


## Kaşenin menüdeki yeri (ekran pikseli). Menü kapalıyken başlığın olduğu yer.
func slot_center(decision: String) -> Vector2:
	var y := HEADER_HEIGHT * 0.5
	if open:
		y = HEADER_HEIGHT + SLOT_HEIGHT * (ORDER.find(decision) + 0.4)
	var screen := get_viewport_rect().size
	return Vector2(screen.x - WIDTH * 0.5, floorf(screen.y * TOP) + y)


func header_center() -> Vector2:
	return get_global_rect().position + Vector2(WIDTH, HEADER_HEIGHT) * 0.5


func _process(delta: float) -> void:
	if not shown:
		open = false
	_slide = move_toward(_slide, 1.0 if shown else 0.0, delta * 6.0)
	_unfold = move_toward(_unfold, 1.0 if open else 0.0, delta * 6.0)
	_layout()
	queue_redraw()


func _layout() -> void:
	var screen := get_viewport_rect().size
	visible = _slide > 0.0
	size = Vector2(WIDTH, HEADER_HEIGHT + roundf(SLOT_HEIGHT * ORDER.size() * _unfold))
	position = Vector2(roundf(screen.x - WIDTH * _slide), floorf(screen.y * TOP))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hover = _part_at(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var part := _part_at(event.position)
		if part == "header":
			open = not open
		elif open and part != "" and part != empty_slot:
			stamp_chosen.emit(part)
		accept_event()


func _part_at(at: Vector2) -> String:
	if at.y < HEADER_HEIGHT:
		return "header"
	var index := int((at.y - HEADER_HEIGHT) / SLOT_HEIGHT)
	return ORDER[index] if index < ORDER.size() else ""


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PANEL_DARK)
	var header := PANEL.lightened(0.12) if _hover == "header" else PANEL
	draw_rect(Rect2(2, 2, WIDTH - 2, HEADER_HEIGHT - 4), header)
	_text(HEADER_HEIGHT - 8, tr("DAMGALAR"), PAPER)
	for i in ORDER.size():
		var top := HEADER_HEIGHT + SLOT_HEIGHT * i
		if top + SLOT_HEIGHT <= size.y + 1.0:
			_draw_slot(ORDER[i], top)
	draw_rect(Rect2(0, 0, 2, size.y), BRASS)
	draw_rect(Rect2(0, 0, WIDTH, 2), BRASS)
	draw_rect(Rect2(0, size.y - 2, WIDTH, 2), BRASS)


func _draw_slot(decision: String, top: float) -> void:
	var style: Dictionary = DKDocumentFace.DECISIONS[decision]
	var ink: Color = style["ink"]
	draw_rect(Rect2(4, top + 1, WIDTH - 6, SLOT_HEIGHT - 4), PANEL.lightened(0.12) if _hover == decision else PANEL)
	if empty_slot == decision:
		draw_rect(Rect2(18, top + 46, WIDTH - 36, 4), PANEL_DARK)
	else:
		# Yandan görünen ahşap saplı kaşe
		var x := WIDTH * 0.5
		draw_rect(Rect2(x - 9, top + 7, 18, 10), WOOD.lightened(0.1))
		draw_rect(Rect2(x - 7, top + 5, 14, 14), WOOD.lightened(0.1))
		draw_rect(Rect2(x - 4, top + 19, 8, 9), WOOD.darkened(0.15))
		draw_rect(Rect2(x - 8, top + 28, 16, 4), WOOD)
		draw_rect(Rect2(x - 28, top + 32, 56, 13), WOOD)
		draw_rect(Rect2(x - 28, top + 32, 56, 2), WOOD.lightened(0.2))
		draw_rect(Rect2(x - 27, top + 45, 54, 5), ink)
	draw_rect(Rect2(14, top + 55, WIDTH - 26, 17), PAPER)
	_text(top + 69, str(style["text"]), ink)


func _text(y: float, text: String, color: Color) -> void:
	draw_string(FONT, Vector2(2, y), text, HORIZONTAL_ALIGNMENT_CENTER, WIDTH - 2, FONT_SIZE, color)
