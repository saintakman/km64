class_name DKLifeCard
extends CanvasLayer
## Yaşam gününün kâğıtları: mektup, dükkân, maaş pusulası, uyku sorusu ve gün sonu gazetesi. Boyu içindeki yazıya göre açılır.
##   card.open({"title": ..., "body": [...], "buttons": [{"id", "text", "off"}], "closable": true})

signal picked(id: String)

const WIDTH := 344.0
const MARGIN := 18.0
const ROW := 26.0

var shown := {}
var shift: DKShiftCard         ## açık mesai kartı

var _shade := ColorRect.new()
var _root := Control.new()
var _buttons := {}


func _init() -> void:
	layer = 8
	visible = false
	_shade.color = Color(0.02, 0.03, 0.05, 0.6)
	_shade.size = Vector2(640, 360)
	add_child(_shade)
	add_child(_root)


func open(card: Dictionary) -> void:
	shown = card
	_clear()
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shade.color.a = 0.6
	if card.has("issue"):
		var sheet := DKNewspaperSheet.new()
		_draw_sheet(sheet, DKNewspaperSheet.SIZE)
		sheet.fill(card["issue"])
	elif card.has("shift"):
		shift = DKShiftCard.new()
		_draw_sheet(shift, DKShiftCard.SIZE)
		shift.fill(card["shift"])
	else:
		_draw_card()
	for id in _buttons:
		if not _buttons[id].disabled:
			_buttons[id].grab_focus()
			break


func close() -> void:
	visible = false
	shown = {}
	_clear()


func press(id: String) -> void:
	if visible and _buttons.has(id) and not _buttons[id].disabled:
		picked.emit(id)


func has_button(id: String) -> bool:
	return _buttons.has(id) and not _buttons[id].disabled


## Kart basılınca düğme değişir.
func swap_button(entry: Dictionary) -> void:
	var old: Button = _buttons.values()[0]
	var at := Rect2(old.position, old.size)
	_buttons.clear()
	old.queue_free()
	_button(_root, entry, at)
	_buttons[entry["id"]].grab_focus()


func _clear() -> void:
	shift = null
	_buttons.clear()
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if event.physical_keycode in [KEY_ESCAPE, KEY_E] and shown.get("closable", true):
		picked.emit("close")


func _draw_card() -> void:
	var inner := WIDTH - MARGIN * 2.0
	var buttons: Array = shown.get("buttons", [])
	var panel := DKMenuStyle.card(_root, Rect2(0, 0, WIDTH, 100))
	DKMenuStyle.label(panel, shown["title"], Rect2(MARGIN, 10, inner, 20), DKMenuStyle.RED, 16)
	var y := 34.0
	if shown.has("sub"):
		DKMenuStyle.label(panel, shown["sub"], Rect2(MARGIN, y - 4.0, inner, 16), DKMenuStyle.FADED)
		y += 16.0
	for line in shown.get("body", []):
		y += _paragraph(panel, tr(line), Rect2(MARGIN, y, inner, 0), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT) + 6.0
	# İki sütunlu satırlar: hesap pusulası
	for row in shown.get("rows", []):
		var last: bool = row == shown["rows"].back()
		if last:
			_rule(panel, Rect2(MARGIN, y + 1.0, inner, 1))
			y += 5.0
		DKMenuStyle.label(panel, row[0], Rect2(MARGIN, y, inner, 16), DKMenuStyle.INK, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
		DKMenuStyle.label(panel, row[1], Rect2(MARGIN, y, inner, 16), DKMenuStyle.INK, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 18.0
	y += 4.0
	for entry in buttons:
		_button(panel, entry, Rect2(MARGIN, y, inner, ROW - 4.0))
		y += ROW
	panel.size.y = y + 10.0
	panel.position = ((Vector2(640, 360) - panel.size) * 0.5).round()


## Gazete ve mesai kartı ekranın ortasında durur, düğme sağ yanda kalır.
func _draw_sheet(sheet: Control, room: Vector2) -> void:
	sheet.size = room
	sheet.position = ((Vector2(640, 360) - sheet.size) * 0.5).round()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR      # eğik damga ve ince çizgi pürüzsüz kalsın
	_root.add_child(sheet)
	_paragraph(_root, tr(shown.get("lead", "")), Rect2(8, 14, sheet.position.x - 20.0, 0), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT, Color(0.8, 0.78, 0.71))
	var x := sheet.position.x + sheet.size.x + 10.0
	_button(_root, shown["buttons"][0], Rect2(x, 326, minf(632.0 - x, 120.0), 22))


func _paragraph(parent: Node, words: String, at: Rect2, font_size: int, align: HorizontalAlignment, color := DKMenuStyle.INK) -> float:
	var label := DKMenuStyle.label(parent, words, at, color, font_size, align)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", -1)
	label.size = Vector2(at.size.x, 1)
	var tall := label.get_line_count() * float(label.get_line_height() - 1) + 1.0
	label.size.y = tall
	return tall


func _rule(parent: Node, rect: Rect2) -> void:
	var line := ColorRect.new()
	line.color = DKMenuStyle.INK
	line.position = rect.position
	line.size = rect.size
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _button(parent: Node, entry: Dictionary, rect: Rect2) -> void:
	var button := DKMenuStyle.button(parent, entry["text"], rect)
	var id: String = entry["id"]
	button.disabled = entry.get("off", false)
	button.pressed.connect(func() -> void: picked.emit(id))
	_buttons[id] = button
