class_name DKDeskPapers
extends CanvasLayer
## Masada açılan iki şey: kural kitapçığı ve yolcunun bavulu. Açıkken masanın kendisi tıklanmaz.
## Kitapçık günün kurallarını documents.json, hikâye günleri ve inspection.json'dan yazar; yasak eşyayı bavulda oyuncu kendisi bulur.

signal closed

const BOOK := Rect2(134, 58, 372, 232)      ## cep boyu
const BOOK_TEXT := 11
const BOOK_TITLE := 14
const BOOK_LEADING := 4.0
const BOOK_MARGIN := 18.0
const BAG := Rect2(160, 70, 320, 216)
const LEATHER := Color8(104, 66, 40)
const BRASS := Color8(176, 136, 66)
const LINING := Color8(150, 132, 104)
const ICONS := preload("res://assets/items/esyalar.png")
const ICON := 96
## assets/items/esyalar.png içindeki sıra (tools/afisler.py)
const ICON_ORDER := ["kazak", "corap", "ekmek", "konserve", "kitap", "termos", "fotograf", "sabun", "oyuncak", "alet", "cay", "iplik", "dosya", "vida", "gazete",
	"telsiz", "doviz", "muhur", "harita", "bildiri", "fisek", "ilac"]

var showing := ""              ## "", "book" ya da "bag"
var spread := 0                ## kitapçığın açık yaprağı
var items: Array = []

var _data: DKDataLoader
var _config: Dictionary
var _day := 1
var _canvas := Control.new()
var _pages: Array = []         ## {"title", "lines"}
var _mouse := Vector2.ZERO


func setup(data: DKDataLoader, config: Dictionary) -> void:
	_data = data
	_config = config
	layer = 7
	visible = false
	_canvas.size = Vector2(640, 360)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)


func open_book(day: int) -> void:
	_day = day
	_pages = _write_pages()
	spread = 0
	_show("book")


func open_bag(contents: Array) -> void:
	items = contents
	_show("bag")


func close() -> void:
	if showing != "":
		showing = ""
		visible = false
		closed.emit()


func turn(direction: int) -> void:
	spread = clampi(spread + direction, 0, ceili(_pages.size() / 2.0) - 1)
	_canvas.queue_redraw()


## Kitapçıktaki bütün satırlar, test için.
func book_text() -> String:
	return "\n".join(_pages.map(func(p: Dictionary) -> String: return p["title"] + "\n" + "\n".join(p["lines"])))


func item_rect(index: int) -> Rect2:
	return Rect2(BAG.position + Vector2(24 + (index % 4) * 70, 62 + (index / 4) * 68), Vector2(62, 60))


func _show(what: String) -> void:
	showing = what
	visible = true
	_canvas.queue_redraw()


func _write_pages() -> Array:
	var order: Array = _data.get_story_day(_day).get("directive", {}).get("rules", []).duplicate()
	var change := _data.document_change_for_day(_day)
	if not change.is_empty():
		order.push_front(change["directive_text"])
	if order.is_empty():
		order = _data.get_story_day(3)["directive"]["rules"].duplicate()
	var valid: Array = []
	for type in _data.documents["types"]:
		var form := _data.current_form(type["key"], _day)
		if not form.is_empty():
			valid.append("%s: %s" % [tr(type["who"]), tr(form["name"])])
	for type in _data.documents["types"]:
		for form in type["forms"]:
			if form["until_day"] != null and _day > int(form["until_day"]):
				valid.append(tr("GEÇERSİZ: %s") % tr(form["name"]))
	var rules: Dictionary = _config["rulebook"]
	var checks: Array = rules["checks"].filter(func(c: Dictionary) -> bool: return _day >= int(c["from_day"])).map(func(c: Dictionary) -> String: return tr(c["text"]))
	var banned: Array = _config["banned"].map(func(id: String) -> String: return tr(_config["items"][id]))
	return _fit_pages([
		{"title": tr("GÜNÜN EMRİ"), "lines": order.map(func(line: String) -> String: return tr(line))},
		{"title": tr("GEÇERLİ BELGELER"), "lines": valid},
		{"title": tr("NEYE BAKILIR"), "lines": checks},
		{"title": tr("SORU VE BAVUL"), "lines": rules["asking"].map(func(line: String) -> String: return tr(line))},
		{"title": tr("YASAK EŞYA"), "lines": banned},
		{"title": tr("MEMURUN SÖZÜ"), "lines": [tr(rules["motto"])]},
	])


## Bir sayfaya sığmayan başlık ardından gelen sayfada sürer.
func _fit_pages(chapters: Array) -> Array:
	var out: Array = []
	var room := BOOK.size.y - 74.0
	for chapter in chapters:
		var lines: Array = []
		var used := 0.0
		for line in chapter["lines"]:
			var tall := _line_height(line)
			if used + tall > room and not lines.is_empty():
				out.append({"title": chapter["title"], "lines": lines})
				lines = []
				used = 0.0
			lines.append(line)
			used += tall
		out.append({"title": chapter["title"], "lines": lines})
	return out


func _line_height(line: String) -> float:
	return DKMenuStyle.SMALL.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, BOOK.size.x * 0.5 - BOOK_MARGIN * 2.0 - 9.0, BOOK_TEXT).y + BOOK_LEADING


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		_canvas.queue_redraw()
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_click(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			close()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_K, KEY_E, KEY_ESCAPE, KEY_SPACE:
					close()
				KEY_A, KEY_LEFT:
					turn(-1)
				KEY_D, KEY_RIGHT:
					turn(1)


func _click(at: Vector2) -> void:
	var area := BOOK if showing == "book" else BAG
	if not area.has_point(at):
		close()
	elif showing == "book":
		turn(1 if at.x > BOOK.get_center().x else -1)


func _draw_canvas() -> void:
	_canvas.draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.45))
	if showing == "book":
		_draw_book()
	elif showing == "bag":
		_draw_bag()


func _draw_book() -> void:
	_canvas.draw_rect(BOOK.grow(4), Color8(92, 28, 26))
	_canvas.draw_rect(BOOK, DKMenuStyle.PAPER)
	var middle := BOOK.get_center().x
	for i in 6:
		_canvas.draw_rect(Rect2(middle - 6 + i, BOOK.position.y, 1, BOOK.size.y), Color(0, 0, 0, 0.03 * i))
	_canvas.draw_rect(Rect2(middle, BOOK.position.y, 1, BOOK.size.y), DKMenuStyle.FADED)
	for side in 2:
		var index := spread * 2 + side
		if index >= _pages.size():
			break
		var x := BOOK.position.x + BOOK_MARGIN + side * BOOK.size.x * 0.5
		var width := BOOK.size.x * 0.5 - BOOK_MARGIN * 2.0
		_canvas.draw_string(DKMenuStyle.BIG, Vector2(x, BOOK.position.y + 27), _pages[index]["title"], HORIZONTAL_ALIGNMENT_LEFT, width, BOOK_TITLE, DKMenuStyle.RED)
		_canvas.draw_rect(Rect2(x, BOOK.position.y + 33, width, 0.5), DKMenuStyle.FADED)
		var y := BOOK.position.y + 49
		for line in _pages[index]["lines"]:
			_canvas.draw_circle(Vector2(x + 2, y - 4), 1.4, DKMenuStyle.RED)
			_canvas.draw_multiline_string(DKMenuStyle.SMALL, Vector2(x + 9, y), line, HORIZONTAL_ALIGNMENT_LEFT, width - 9, BOOK_TEXT, -1, DKMenuStyle.INK)
			y += _line_height(line)
		_canvas.draw_string(DKMenuStyle.SMALL, Vector2(x, BOOK.end.y - 11), str(index + 1), HORIZONTAL_ALIGNMENT_RIGHT if side == 1 else HORIZONTAL_ALIGNMENT_LEFT, width, 10, DKMenuStyle.FADED)
	_footer(tr("Sayfaya tıkla: çevir · K: kapat"), BOOK.end.y + 22)


func _draw_bag() -> void:
	# Açık kapak, sonra gövde ve kumaş astar
	_canvas.draw_rect(Rect2(BAG.position + Vector2(6, -26), Vector2(BAG.size.x - 12, 60)), LEATHER.darkened(0.3))
	_canvas.draw_rect(Rect2(BAG.position + Vector2(14, -18), Vector2(BAG.size.x - 28, 50)), LINING.darkened(0.35))
	_canvas.draw_rect(Rect2(BAG.position + Vector2(0, 36), BAG.size - Vector2(0, 36)), LEATHER)
	_canvas.draw_rect(Rect2(BAG.position + Vector2(10, 46), BAG.size - Vector2(20, 56)), LINING)
	for x in [40.0, BAG.size.x - 58.0]:
		_canvas.draw_rect(Rect2(BAG.position + Vector2(x, 34), Vector2(18, 12)), BRASS)
	var hovered := ""
	for i in items.size():
		var rect := item_rect(i)
		if rect.has_point(_mouse):
			hovered = items[i]
			_canvas.draw_rect(rect, LINING.lightened(0.18))
		_canvas.draw_texture_rect_region(ICONS, Rect2(rect.position + Vector2(7, 6), Vector2(48, 48)), Rect2(ICON_ORDER.find(items[i]) * ICON, 0, ICON, ICON))
	_footer(tr(_config["items"][hovered]) if hovered != "" else tr("Eşyanın üstüne gel: adı · Sağ tık: kapat"), BAG.end.y + 22)


func _footer(text: String, y: float) -> void:
	_canvas.draw_string_outline(DKMenuStyle.SMALL, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 640, 13, 3, Color.BLACK)
	_canvas.draw_string(DKMenuStyle.SMALL, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 640, 13, DKMenuStyle.PAPER)
