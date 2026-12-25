class_name DKMapMenu
extends CanvasLayer
## Tam ekran harita: canlı konum, işaretleme ve garlara ışınlanma. İşaretler duvardaki haritayla ortaktır.

signal closed
signal travel_requested(code: String)   ## bir gara tıklandı: oraya ışınlan

const NAMES := {"cross": "Çarpı", "circle": "Daire", "question": "Soru", "alert": "Ünlem"}
const BUTTON := Vector2(24, 22)
const BUTTONS_AT := Vector2(20, 324)
const HELP := "Gara tıkla: ışınlan · Boş yere tıkla: işaretle · Sağ tık: sil · M: kapat"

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
		chart.corner_text = tr("%s · Km %.1f") % [clock, km]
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
	var code := chart.station_at(at)
	if code != "":
		travel_requested.emit(code)
	elif at.y < BUTTONS_AT.y - 4 and at.y > 34:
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
		if name_key == kind:
			_tools.draw_rect(rect, DKRouteChart.FAINT)
			_tools.draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 2), Vector2(rect.size.x, 2)), DKRouteChart.TRAIN)
		DKRouteChart.draw_mark(_tools, name_key, rect.position + Vector2(12, 10))
	_write(tr(NAMES[kind]), Vector2(BUTTONS_AT.x + 4 * (BUTTON.x + 6) + 4, 339), DKRouteChart.INK)
	var help := tr(HELP)
	_write(help, Vector2(620 - DKType.width(DKRouteChart.FONT, help, DKRouteChart.FONT_SIZE), 339), DKRouteChart.FADED)
	var code := chart.station_at(_pointer)
	if code != "":
		_draw_station_hint(code)
		return
	# İmleçteki kilometre fareyi izler
	var km := DKRouteChart.km_near(_pointer)
	if km >= 0.0:
		_write(tr("Km %d") % roundi(km), _pointer + Vector2(10, -8), DKRouteChart.TRAIN)


## İmlecin altındaki gar: çevresine halka, altına "ışınlan" etiketi.
func _draw_station_hint(code: String) -> void:
	var at := DKRouteChart.point_at(chart.data.station_km(code))
	_tools.draw_arc(at, 10.0, 0.0, TAU, 32, DKRouteChart.TRAIN, 2.0, true)
	var words := tr("Işınlan: %s") % code
	var wide := DKType.width(DKRouteChart.FONT, words, DKRouteChart.FONT_SIZE)
	var box := Rect2(clampf(at.x - wide * 0.5 - 6.0, 10.0, chart.size.x - wide - 22.0), at.y + 14.0, wide + 12.0, 18.0)
	_tools.draw_style_box(DKMenuStyle.box(DKRouteChart.TRAIN, DKRouteChart.TRAIN, 0), box)
	_write(words, box.position + Vector2(6, 13), DKRouteChart.PAPER)


func _write(text: String, at: Vector2, color: Color) -> void:
	_tools.draw_string(DKRouteChart.FONT, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, DKRouteChart.FONT_SIZE, color)
