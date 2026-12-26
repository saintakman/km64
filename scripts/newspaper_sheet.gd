class_name DKNewspaperSheet
extends Control
## Kuzeyin Sesi'nin sayfası: başlık, manşet, fotoğraf, düzeltme kutusu ve küçük haberler. Yazılar hep Türkçedir.
## Metin: data/newspapers.json (manşet, düzeltme, hava) ve data/life.json "newspaper" (fotoğraf, küçük haberler).

const SIZE := Vector2(426, 346)
const EDGE := 13.0
const PAPER := Color8(230, 222, 199)
const INK := Color8(31, 27, 23)
const STAIN := preload("res://assets/newspaper/kagit.png")
const SIDE := 76.0             ## yan sütunların eni
const GAP := 8.0
const COLUMNS := 54.0          ## haberlerin başladığı en üst yer, başlık çizgisinin altı
const STRIP := 298.0           ## alt şeridin üstü

var lowest := 0.0              ## haberlerin bittiği en alt yer, STRIP altına inmemeli


func fill(issue: Dictionary) -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := Panel.new()
	sheet.size = SIZE
	sheet.add_theme_stylebox_override("panel", DKMenuStyle.box(PAPER, Color8(150, 142, 120), 0, 0))
	add_child(sheet)
	var inner := SIZE.x - EDGE * 2.0
	_line("Bütün yurttaşların tek gazetesi", Rect2(EDGE, 3, 130, 9), 6, HORIZONTAL_ALIGNMENT_LEFT)
	_line("Okunması tavsiye edilir", Rect2(SIZE.x - EDGE - 130.0, 3, 130, 9), 6, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(issue["title"], Rect2(EDGE, 7, inner, 38), 32, HORIZONTAL_ALIGNMENT_CENTER, true)
	_rule(Rect2(EDGE, 45, inner, 2))
	for column in [["Sayı %d" % issue["issue"], HORIZONTAL_ALIGNMENT_LEFT], ["Korvan, %s" % issue["date"], HORIZONTAL_ALIGNMENT_CENTER], [issue["price"], HORIZONTAL_ALIGNMENT_RIGHT]]:
		_line(column[0], Rect2(EDGE, 46.5, inner, 10), 7, column[1])
	_rule(Rect2(EDGE, 57, inner, 0.5))
	# Manşet tek satıra sığana kadar küçülür
	var head := 23
	while head > 10 and DKType.width(DKType.NEWS_BOLD, issue["main_headline"], head) > inner:
		head -= 1
	_line(issue["main_headline"], Rect2(EDGE, 58, inner, 27), head, HORIZONTAL_ALIGNMENT_CENTER, true)
	_line(issue["subhead"], Rect2(EDGE, 83, inner, 12), 9, HORIZONTAL_ALIGNMENT_CENTER)
	_rule(Rect2(EDGE, 97, inner, 0.5))
	_columns(issue)
	_strip(issue["strip"])
	var stain := TextureRect.new()
	stain.texture = STAIN
	stain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stain.size = SIZE
	stain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stain)


func _columns(issue: Dictionary) -> void:
	var top := 101.0
	var left := EDGE
	var middle := left + SIDE + GAP * 2.0
	var wide := SIZE.x - (EDGE + SIDE + GAP * 2.0) * 2.0
	var right := middle + wide + GAP * 2.0
	for x in [middle - GAP, right - GAP]:
		_rule(Rect2(x, top, 0.5, STRIP - top - 6.0))
	var y := top
	for story in issue["shorts"]:
		y = _story(story, left, y, SIDE)
	# Orta: fotoğraf, altyazı, iki sütun haber
	var photo := TextureRect.new()
	photo.texture = load(issue["photo"])
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo.position = Vector2(middle, top)
	photo.size = Vector2(wide, 104)
	add_child(photo)
	_frame(Rect2(middle, top, wide, 104), 0.5)
	_line(issue["caption"], Rect2(middle, top + 104.5, wide, 9), 6, HORIZONTAL_ALIGNMENT_CENTER)
	var half := (wide - GAP) * 0.5
	_text(issue["main_body"], Rect2(middle, top + 116.0, half, 0), 9)
	_text(issue["more"], Rect2(middle + half + GAP, top + 116.0, half, 0), 9)
	# Sağ: düzeltme kutusu, kısa haber, hava
	var tall := _story([issue["side_label"], issue["side_body"]], right + 4.0, top + 3.0, SIDE - 8.0) - 3.0
	_frame(Rect2(right, top, SIDE, tall - top + 1.0), 0.5)
	_frame(Rect2(right + 1.5, top + 1.5, SIDE - 3.0, tall - top - 2.0), 0.5)
	y = _story(_split(issue["brief"]), right, tall + 6.0, SIDE)
	_story(["Hava", issue["weather"]], right, y, SIDE)


func _strip(strip: Dictionary) -> void:
	var inner := SIZE.x - EDGE * 2.0
	_rule(Rect2(EDGE, STRIP - 3.0, inner, 0.5))
	_rule(Rect2(EDGE, STRIP - 1.0, inner, 0.5))
	var third := inner / 3.0
	_story(strip["left"], EDGE, STRIP + 4.0, third - GAP)
	_story(strip["right"], EDGE + third * 2.0 + GAP, STRIP + 4.0, third - GAP)
	var box := _rule(Rect2(EDGE + third, STRIP + 5.0, third, 31))
	box.color = INK
	_line(strip["slogan"][0], Rect2(EDGE + third, STRIP + 7.0, third, 13), 9, HORIZONTAL_ALIGNMENT_CENTER, true, PAPER)
	_line(strip["slogan"][1], Rect2(EDGE + third, STRIP + 20.0, third, 12), 8, HORIZONTAL_ALIGNMENT_CENTER, false, PAPER)


## "Posta: ..." biçimindeki haberi başlık ve metne ayırır.
static func _split(brief: String) -> Array:
	var cut := brief.find(": ")
	return [brief.left(cut), brief.substr(cut + 2)]


## Küçük haber yazar, altındaki boş yeri döndürür.
func _story(story: Array, x: float, y: float, wide: float) -> float:
	y += _text(story[0], Rect2(x, y, wide, 0), 10, true)
	return y + _text(story[1], Rect2(x, y, wide, 0), 8) + 5.0


func _text(words: String, at: Rect2, font_size: int, bold := false) -> float:
	var label := _line(words, at, font_size, HORIZONTAL_ALIGNMENT_LEFT, bold, INK, true)
	label.size = Vector2(at.size.x, 1)
	var tall := label.get_line_count() * float(label.get_line_height() - 1)
	label.size.y = tall
	if at.position.y < STRIP:
		lowest = maxf(lowest, at.position.y + tall)
	return tall + 1.0


func _line(words: String, at: Rect2, font_size: int, align: HorizontalAlignment, bold := false, color := INK, wrap := false) -> Label:
	var label := DKMenuStyle.label(self, words, at, color, font_size, align)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # aralıktan önce: en küçük en ondan sonra yeniden ölçülür
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_override("font", DKType.NEWS_BOLD if bold else DKType.NEWS)
	label.add_theme_constant_override("line_spacing", -1)
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.size = at.size
	return label


func _rule(rect: Rect2) -> ColorRect:
	var line := ColorRect.new()
	line.color = INK
	line.position = rect.position
	line.size = rect.size
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	return line


func _frame(rect: Rect2, width: float) -> void:
	_rule(Rect2(rect.position, Vector2(rect.size.x, width)))
	_rule(Rect2(rect.position + Vector2(0, rect.size.y - width), Vector2(rect.size.x, width)))
	_rule(Rect2(rect.position, Vector2(width, rect.size.y)))
	_rule(Rect2(rect.position + Vector2(rect.size.x - width, 0), Vector2(width, rect.size.y)))
