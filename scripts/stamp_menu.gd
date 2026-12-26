class_name DKStampMenu
extends Control
## Sağdaki damga seçimi: iki ince halka, 1 Onay ve 2 Red. Belge ele alınınca belirir.
## Yalnızca seçimi bildirir, kaşeyi ele alan ve basan DKDoorDesk'tir.

signal stamp_chosen(decision: String)

const ORDER := ["approve", "reject"]
const NAMES := {"approve": "Onay", "reject": "Red"}
const FILLS := {"approve": Color8(47, 143, 85), "reject": Color8(200, 50, 42)}
const X := 562.0               ## halkaların ortası
const TOP := 172.0
const GAP := 40.0
const RADIUS := 14.0
const FONT_SIZE := 16
const NAME_ROOM := 51.0        ## adın sığacağı yer; uzun çeviri küçülür
const REACH := 74.0            ## halkadan sağa tıklanabilen yer

var shown := false
var empty_slot := ""           ## eldeki kaşenin yeri soluk çizilir

var _fade := 0.0
var _hover := ""


func _ready() -> void:
	size = Vector2(640, 360)
	modulate.a = 0.0
	mouse_exited.connect(func() -> void: _hover = "")


## Kaşenin menüdeki yeri (ekran pikseli).
func slot_center(decision: String) -> Vector2:
	return Vector2(X, TOP + GAP * ORDER.find(decision))


func _part_at(point: Vector2) -> String:
	for decision in ORDER:
		var center := slot_center(decision)
		if Rect2(center - Vector2(RADIUS + 4, GAP * 0.5), Vector2(RADIUS + 4 + REACH, GAP)).has_point(point):
			return decision
	return ""


func _has_point(point: Vector2) -> bool:
	return shown and _part_at(point) != ""


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0 if shown else 0.0, delta * 6.0)
	modulate.a = _fade
	visible = _fade > 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_hover = _part_at(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _hover != "" and _hover != empty_slot:
			stamp_chosen.emit(_hover)
		accept_event()


func _draw() -> void:
	for i in ORDER.size():
		var decision: String = ORDER[i]
		var center := slot_center(decision)
		var color := Color(1, 1, 1, 0.4 if empty_slot == decision else 1.0)
		draw_circle(center, RADIUS, FILLS[decision] if _hover == decision or empty_slot == decision else Color(0, 0, 0, 0.25), true, -1.0, true)
		draw_arc(center, RADIUS, 0.0, TAU, 48, color, 1.25, true)
		_text(Vector2(center.x - RADIUS, center.y + 4.5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2.0, 12, color)
		var title := tr(NAMES[decision])
		var title_size := FONT_SIZE
		while title_size > 11 and DKType.width(DKMenuStyle.font_for(title_size), title, title_size) > NAME_ROOM:
			title_size -= 1
		_text(Vector2(center.x + RADIUS + 9.0, center.y + 5.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, color)


func _text(at: Vector2, text: String, align: HorizontalAlignment, wide: float, font_size: int, color: Color) -> void:
	var font := DKMenuStyle.font_for(font_size)
	draw_string_outline(font, at + Vector2(0, 1), text, align, wide, font_size, 5, Color(0, 0, 0, 0.4 * color.a))
	draw_string(font, at, text, align, wide, font_size, color)
