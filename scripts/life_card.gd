class_name DKLifeCard
extends CanvasLayer
## Yaşam gününün kâğıtları: mektup, dükkân, maaş pusulası, uyku sorusu ve gün sonu gazetesi. Boyu içindeki yazıya göre açılır.
##   card.open({"title": ..., "body": [...], "buttons": [{"id", "text", "off"}], "closable": true})

signal picked(id: String)

const WIDTH := 344.0
const MARGIN := 18.0
const ROW := 26.0
const PAPER := Color8(226, 219, 198)
const HEAD_FONT := 24

var shown := {}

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
	_shade.color.a = 1.0 if card.get("dark", false) else 0.6
	if card.has("issue"):
		_draw_newspaper(card["issue"], str(card["lead"]))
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


func _clear() -> void:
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


## Kuzeyin Sesi: başlık, manşet, düzeltme kutusu, kısa haber ve hava.
func _draw_newspaper(issue: Dictionary, lead: String) -> void:
	DKMenuStyle.label(_root, lead, Rect2(0, 4, 640, 16), Color(0.72, 0.71, 0.66))
	var sheet := DKMenuStyle.card(_root, Rect2(130, 24, 380, 296))
	sheet.add_theme_stylebox_override("panel", DKMenuStyle.box(PAPER, Color8(150, 142, 120), 1, 0))
	var ink := DKMenuStyle.INK
	DKMenuStyle.label(sheet, issue["title"], Rect2(14, 4, 352, 34), ink, 32)
	_rule(sheet, Rect2(14, 42, 352, 2))
	DKMenuStyle.label(sheet, "Sayı %d" % issue["issue"], Rect2(16, 44, 110, 14), DKMenuStyle.FADED, 11, HORIZONTAL_ALIGNMENT_LEFT)
	DKMenuStyle.label(sheet, issue["date"], Rect2(14, 44, 352, 14), DKMenuStyle.FADED, 11)
	DKMenuStyle.label(sheet, issue["price"], Rect2(254, 44, 110, 14), DKMenuStyle.FADED, 11, HORIZONTAL_ALIGNMENT_RIGHT)
	_rule(sheet, Rect2(14, 60, 352, 1))
	var y := 64.0
	y += _paragraph(sheet, issue["main_headline"], Rect2(16, y, 348, 0), HEAD_FONT, HORIZONTAL_ALIGNMENT_CENTER) + 4.0
	y += _paragraph(sheet, issue["main_body"], Rect2(16, y, 348, 0), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT) + 8.0
	_rule(sheet, Rect2(14, y, 352, 1))
	y += 6.0
	var left := _paragraph(sheet, str(issue["side_label"]).to_upper(), Rect2(16, y, 164, 0), 11, HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.RED)
	left += _paragraph(sheet, issue["side_body"], Rect2(16, y + left, 164, 0), 12, HORIZONTAL_ALIGNMENT_LEFT)
	var right := _paragraph(sheet, issue["brief"], Rect2(198, y, 166, 0), 12, HORIZONTAL_ALIGNMENT_LEFT) + 6.0
	right += _paragraph(sheet, "Hava: " + str(issue["weather"]), Rect2(198, y + right, 166, 0), 11, HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.FADED)
	_rule(sheet, Rect2(189, y, 1, maxf(left, right)))
	y += maxf(left, right) + 10.0
	sheet.size.y = maxf(y, 250.0)
	_button(_root, shown["buttons"][0], Rect2(240, minf(sheet.position.y + sheet.size.y + 6.0, 332.0), 160, 22))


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
