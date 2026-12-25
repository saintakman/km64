class_name DKLogMenu
extends CanvasLayer
## Açık seyir defteri. Alttaki not kâğıtlarına tıklanınca satır el yazısıyla yazılır; sayfa yırtılabilir. Tren bu sırada gitmeye devam eder.

signal closed

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const PAPER := Color8(226, 217, 192)
const INK := Color8(42, 41, 38)
const FADED := Color8(150, 140, 118)
const PEN := Color8(38, 48, 104)
const RED := Color8(172, 30, 28)
const PAGE := Rect2(12, 10, 616, 298)
const FIRST_LINE := 78.0
const LINE_GAP := 23.0
const SLIP := Vector2(148, 28)
const TEAR := Rect2(500, 20, 116, 22)
const PREVIOUS := Rect2(248, 282, 24, 20)
const NEXT := Rect2(368, 282, 24, 20)
const LETTER_SECONDS := 0.032   ## 66 harflik satır oyunda yaklaşık 20 saniye sürer
const HELP := "Nota tıkla: yaz · E: kapat"

var book: DKLogBook
var title := ""
var page := 0
var letters := -1              ## yazılmakta olan son satırın görünen harfi, -1 yazılmıyor

var _canvas := Control.new()
var _time := 0.0
var _asked := false            ## yırtma onay bekliyor


func setup(log_book: DKLogBook) -> void:
	book = log_book
	layer = 7
	visible = false
	_canvas.size = Vector2(640, 360)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_page)
	add_child(_canvas)
	book.changed.connect(_canvas.queue_redraw)


func open(heading: String) -> void:
	title = heading
	page = book.page_count() - 1
	letters = -1
	_asked = false
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_canvas.queue_redraw()


func close() -> void:
	if visible:
		visible = false
		letters = -1
		closed.emit()


func is_writing() -> bool:
	return letters >= 0


func _process(delta: float) -> void:
	if not visible or letters < 0:
		return
	_time += delta
	if _time < LETTER_SECONDS:
		return
	var step := int(_time / LETTER_SECONDS)
	_time -= step * LETTER_SECONDS
	if letters / 16 != (letters + step) / 16:
		book.scratch()
	letters += step
	if letters >= str(book.entries.back()["line"]).length():
		letters = -1
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			click(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			close()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_ESCAPE]:
			close()


func click(at: Vector2) -> void:
	if is_writing():
		return
	if TEAR.has_point(at) and not book.entries.is_empty():
		if _asked:
			book.tear_page(page)
			page = mini(page, book.page_count() - 1)
		_asked = not _asked
	else:
		_asked = false
		if PREVIOUS.has_point(at):
			page = maxi(page - 1, 0)
		elif NEXT.has_point(at):
			page = mini(page + 1, book.page_count() - 1)
		else:
			for i in book.pending.size():
				if slip_rect(i).has_point(at):
					write(book.pending[i])
					break
	_canvas.queue_redraw()


func write(note: Dictionary) -> void:
	letters = 0
	_time = 0.0
	book.write(note)
	book.scratch()
	page = book.page_count() - 1


func slip_rect(index: int) -> Rect2:
	return Rect2(Vector2(14 + index * (SLIP.x + 7), 322), SLIP)


func _draw_page() -> void:
	_canvas.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.03, 0.05, 0.55))
	_canvas.draw_rect(PAGE.grow(4), Color8(43, 50, 43))
	_canvas.draw_rect(PAGE, PAPER)
	_text("SEYİR DEFTERİ · MV-761", Vector2(28, 37), INK)
	_text(title, Vector2(228, 37), FADED)
	_canvas.draw_line(Vector2(24, 50), Vector2(616, 50), INK, 2.0)
	_canvas.draw_line(Vector2(56, 50), Vector2(56, 276), Color(RED, 0.5), 1.0)
	for i in DKLogBook.LINES_PER_PAGE:
		var y := FIRST_LINE + i * LINE_GAP
		_canvas.draw_line(Vector2(24, y), Vector2(616, y), Color(FADED, 0.55), 1.0)
	var rows := book.page(page)
	for i in rows.size():
		var y := FIRST_LINE + i * LINE_GAP - 4.0
		var line: String = rows[i]["line"]
		if is_writing() and rows[i] == book.entries.back():
			line = line.left(letters)
		_text("G%d" % rows[i]["day"], Vector2(28, y), FADED)
		_handwriting(line, Vector2(64, y))
	if book.entries.is_empty() and book.pending.is_empty():
		_text("Pencereden dikkatini çeken bir şeye bak, not kendiliğinden düşer.", Vector2(64, FIRST_LINE - 4), FADED)
	if not book.entries.is_empty():
		_button(TEAR, "Emin misin?" if _asked else "Sayfayı yırt", RED if _asked else INK)
	if book.page_count() > 1:
		_button(PREVIOUS, "<", INK)
		_button(NEXT, ">", INK)
	_text(tr("Sayfa %d") % (page + 1), Vector2(290, 297), FADED)
	_text(HELP, Vector2(400, 297), FADED)
	for i in mini(book.pending.size(), 4):
		var rect := slip_rect(i)
		_canvas.draw_rect(Rect2(rect.position + Vector2(2, 2), rect.size), Color(0, 0, 0, 0.35))
		_canvas.draw_rect(rect, Color8(240, 230, 186))
		_canvas.draw_rect(rect, INK, false, 1.0)
		_text(book.pending[i]["note"], rect.position + Vector2(8, 20), INK)


## Yatık, harfleri hafif oynak el yazısı.
func _handwriting(line: String, at: Vector2) -> void:
	for i in line.length():
		var hop := roundf(sin(i * 2.3 + at.y) * 0.8)
		_canvas.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.24, 1), at + Vector2(i * 8.0, hop)))
		_canvas.draw_string(FONT, Vector2.ZERO, line[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PEN)
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _button(rect: Rect2, text: String, color: Color) -> void:
	_canvas.draw_rect(rect, color, false, 1.0)
	_text(text, rect.position + Vector2((rect.size.x - text.length() * 8.0) * 0.5, 16), color)


func _text(text: String, at: Vector2, color: Color) -> void:
	_canvas.draw_string(FONT, at.round(), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
