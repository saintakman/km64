class_name DKShiftCard
extends Control
## Gün sonunda basılan mesai kartı: günün satırları, 35 delik yeri ve damga. punch() bugünün deliğini açar, damgayı indirir.

signal hit                    ## damga kâğıda değdi

const SIZE := Vector2(246, 334)
const EDGE := 17.0
const CARD := Color8(217, 185, 138)
const INK := Color8(31, 27, 23)
const HOLE := Color8(18, 14, 11)
const DAYS := 35
const PER_ROW := 18
const NOTCH := 23.0           ## kesik köşe

var _day := 1
var _punched := false
var _stamp := Control.new()


func fill(card: Dictionary) -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_day = card["day"]
	var inner := SIZE.x - EDGE * 2.0
	_line("GÜNLÜK MESAİ KARTI", Rect2(EDGE, 10, inner, 20), 17, HORIZONTAL_ALIGNMENT_LEFT, DKType.SIGN)
	_line(tr("Kuzey Demiryolları · Sefer 761 · Gün %d/%d") % [_day, DAYS], Rect2(EDGE, 30, inner, 10), 7, HORIZONTAL_ALIGNMENT_LEFT)
	var y := 48.0
	for row in card["rows"]:
		var last: bool = row == card["rows"].back()
		var font: Font = DKType.SIGN if last else DKType.TYPED
		_line(row[0], Rect2(EDGE, y, inner, 15), 11 if last else 9, HORIZONTAL_ALIGNMENT_LEFT, font)
		_line(row[1], Rect2(EDGE, y, inner, 15), 11 if last else 9, HORIZONTAL_ALIGNMENT_RIGHT, font)
		y += 18.0
	y += 5.0
	for words in card["notes"]:
		var note := _line(words, Rect2(EDGE, y, 128, 0), 8, HORIZONTAL_ALIGNMENT_LEFT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.size = Vector2(128, 1)
		y += note.get_line_count() * float(note.get_line_height()) + 4.0
	_build_stamp()


func punch() -> void:
	_punched = true
	queue_redraw()
	_stamp.visible = true
	_stamp.scale = Vector2.ONE * 1.9
	_stamp.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_stamp, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_stamp, "modulate:a", 0.86, 0.1)
	tween.tween_callback(func() -> void: hit.emit())


func is_punched() -> bool:
	return _punched


func _build_stamp() -> void:
	_stamp.size = Vector2(88, 46)
	_stamp.position = Vector2(SIZE.x - 102.0, SIZE.y - 100.0)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.rotation_degrees = -11.0
	_stamp.visible = false
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stamp)
	var frame := Panel.new()
	frame.size = _stamp.size
	frame.add_theme_stylebox_override("panel", DKMenuStyle.box(Color.TRANSPARENT, DKMenuStyle.RED, 2, 0))
	_stamp.add_child(frame)
	var big := DKMenuStyle.label(_stamp, tr("GÜN %d") % _day, Rect2(0, 1, 88, 26), DKMenuStyle.RED, 21)
	var small := DKMenuStyle.label(_stamp, "KAPANDI", Rect2(0, 25, 88, 16), DKMenuStyle.RED, 13)
	for label in [big, small]:
		label.add_theme_font_override("font", DKType.SIGN)


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x - NOTCH, 0), Vector2(SIZE.x, NOTCH), SIZE, Vector2(0, SIZE.y)]), CARD)
	draw_texture_rect_region(DKNewspaperSheet.STAIN, Rect2(0, NOTCH, SIZE.x, SIZE.y - NOTCH), Rect2(0, 0, SIZE.x, SIZE.y - NOTCH))
	draw_rect(Rect2(EDGE, 43, SIZE.x - EDGE * 2.0, 1), INK)
	for i in 8:
		draw_rect(Rect2(EDGE, 64.0 + i * 18.0, SIZE.x - EDGE * 2.0, 0.5), Color(INK, 0.35))
	var step := (SIZE.x - EDGE * 2.0) / PER_ROW
	for i in DAYS:
		var hole := Rect2(EDGE + (i % PER_ROW) * step + 2.0, SIZE.y - 40.0 + (i / PER_ROW) * 17.0, 6, 11)
		if i < _day - 1 or (i == _day - 1 and _punched):
			draw_rect(hole, HOLE)
		else:
			draw_rect(hole, Color(INK, 0.45), false, 0.75)


func _line(words: String, at: Rect2, font_size: int, align: HorizontalAlignment, font: Font = DKType.TYPED) -> Label:
	var label := DKMenuStyle.label(self, words, at, INK, font_size, align)
	label.add_theme_font_override("font", font)
	label.size = at.size
	return label
