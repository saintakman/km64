class_name DKMapMenu
extends CanvasLayer
## Tam ekran harita: canlı konum ve işaretleme. İşaretler duvardaki haritayla ortaktır.

signal closed

const NAMES := {"cross": "Çarpı", "circle": "Daire", "question": "Soru", "alert": "Ünlem"}
const BUTTON := Vector2(76, 22)
const BUTTONS_AT := Vector2(16, 304)
const HELP := "Sol tık: işaretle · Sağ tık: sil · 1-4: işaret seç · M: kapat"

var chart := DKRouteChart.new()
var marks: DKRouteMarks
var kind := "cross"

var _tools := Control.new()
var _pointer := Vector2.ZERO


func setup(data: DKDataLoader, route_marks: DKRouteMarks) -> void:
	layer = 7
	visible = false
	marks = route_marks
	chart.data = data
	chart.marks = marks
	marks.changed.connect(chart.queue_redraw)
	add_child(chart)
	_tools.size = chart.size
	_tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tools.draw.connect(_draw_tools)
	add_child(_tools)


func open() -> void:
	visible = true
	_pointer = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Trenin yeri ve bu seferin garları.
func show_position(km: float, calls: Array, clock: String) -> void:
	if visible:
		chart.km = km
		chart.calls = calls
		chart.corner_text = "%s · Km %.1f" % [clock, km]
		chart.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_pointer = event.position
		_tools.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			click(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			marks.remove_at(event.position)
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo:
			return
		match event.physical_keycode:
			KEY_M, KEY_E, KEY_ESCAPE:
				close()
			KEY_1, KEY_2, KEY_3, KEY_4:
				_choose(DKRouteMarks.KINDS[event.physical_keycode - KEY_1])


func click(at: Vector2) -> void:
	for i in DKRouteMarks.KINDS.size():
		if _button(i).has_point(at):
			_choose(DKRouteMarks.KINDS[i])
			return
	if at.y < BUTTONS_AT.y - 4 and at.y > 34:
		marks.add(kind, at.round())


func _choose(new_kind: String) -> void:
	kind = new_kind
	_tools.queue_redraw()


func _button(index: int) -> Rect2:
	return Rect2(BUTTONS_AT + Vector2(index * (BUTTON.x + 6), 0), BUTTON)


func _draw_tools() -> void:
	for i in DKRouteMarks.KINDS.size():
		var name_key: String = DKRouteMarks.KINDS[i]
		var rect := _button(i)
		_tools.draw_rect(rect, Color8(214, 204, 178) if name_key == kind else DKRouteChart.PAPER)
		_tools.draw_rect(rect, DKRouteChart.INK, false, 2.0 if name_key == kind else 1.0)
		DKRouteChart.draw_mark(_tools, name_key, rect.position + Vector2(14, 11))
		_tools.draw_string(DKRouteChart.FONT, rect.position + Vector2(28, 17), NAMES[name_key], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DKRouteChart.INK)
	var km := DKRouteChart.km_near(_pointer)
	if km >= 0.0:
		_tools.draw_string(DKRouteChart.FONT, Vector2(424, 321), "İmleç: Km %d" % roundi(km), HORIZONTAL_ALIGNMENT_RIGHT, 200, 16, DKRouteChart.INK)
	_tools.draw_string(DKRouteChart.FONT, Vector2(16, 347), HELP, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DKRouteChart.INK)
