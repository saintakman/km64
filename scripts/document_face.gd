class_name DKDocumentFace
extends Control
## Bir belgenin tek yüzünü piksel fontla çizer. DKDeskDocument bunu dokuya çevirir.

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const FONT_SIZE := 16
const INK := Color8(44, 40, 46)
const FADED := Color8(112, 104, 96)
const STAMP := Color8(104, 58, 132)
const STAMP_ALPHA := 0.6
const DECISION_SIZE := Vector2i(112, 50)  ## 56 x 25 mm kaşe
const DECISIONS := {
	"approve": {"text": "ONAY", "ink": Color8(24, 104, 62)},
	"reject": {"text": "RED", "ink": Color8(176, 32, 34)},
}

var doc_key := ""
var form := ""
var title := ""
var paper := Color.WHITE
var fields: Dictionary = {}
var visuals: Dictionary = {}
var is_back := false

var _decision := ""
var _decision_center := Vector2.ZERO
var _decision_angle := 0.0


func set_decision(decision: String, pixel: Vector2i, angle: float) -> void:
	_decision = decision
	_decision_center = Vector2(pixel)
	_decision_angle = angle
	queue_redraw()


func _draw() -> void:
	_draw_paper()
	if is_back:
		_draw_back()
		return
	match doc_key:
		"travel_slip":
			_draw_travel_slip()
		"residence_card":
			_draw_booklet("Kayıtlı yer", "registered_city")
		"foreign_permit":
			_draw_foreign_permit()
		"ministry_pass":
			_draw_ministry_pass()
		"duty_permit":
			_draw_duty_permit()
		"zone_permit":
			_draw_zone_permit()
	if _decision != "":
		_draw_decision()


func _draw_paper() -> void:
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
	if form == "KART":
		var cut := 18.0
		shape = PackedVector2Array([Vector2.ZERO, Vector2(w - cut, 0), Vector2(w, cut), Vector2(w, h), Vector2(0, h)] if not is_back
			else [Vector2(cut, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h), Vector2(0, cut)])
	draw_colored_polygon(shape, paper)
	draw_rect(Rect2(0, h - 2, w, 2), paper.darkened(0.25))
	# Kâğıt dokusu: her belgede aynı kalan seyrek lekeler
	var noise := RandomNumberGenerator.new()
	noise.seed = hash(form + str(is_back))
	for _i in int(w * h / 90.0):
		draw_rect(Rect2(noise.randi_range(2, int(w) - 20), noise.randi_range(18, int(h) - 4), noise.randi_range(1, 3), 1), paper.darkened(noise.randf_range(0.03, 0.09)))


func _draw_back() -> void:
	_text(Vector2(10, 22), "K.B.İ.C. DEMİRYOLU İDARESİ" if size.x > 230 else "DEMİRYOLU İDARESİ", FADED)
	draw_rect(Rect2(10, 28, size.x - 20, 1), FADED)
	if fields.get("back_symbol") == "broken_switch":
		# Kuzey Hattı'nın kurşun kalem işareti: kırık makas
		var c := Vector2(size.x * 0.5, size.y * 0.55)
		var pencil := Color8(84, 82, 88)
		draw_line(c + Vector2(-26, 26), c + Vector2(-4, 4), pencil, 2.0)
		draw_line(c + Vector2(4, -6), c + Vector2(24, -26), pencil, 2.0)
		draw_line(c + Vector2(-2, 26), c + Vector2(-2, -26), pencil, 2.0)


func _draw_travel_slip() -> void:
	var edge := size.y - 44.0
	_text(Vector2(10, 20), title)
	_text_right(size.x - 10, 20, form, FADED)
	draw_rect(Rect2(10, 26, size.x - 20, 2), INK)
	_field(44, "Ad", fields["passenger_name"])
	_field(64, "Sefer", fields["train_no"])
	_field(84, "Tarih", fields["date"])
	_text(Vector2(10, 106), "Güzergâh", FADED)
	_text(Vector2(10, 122), str(fields["route"]))
	_field(144, "Ücret", fields["fare"])
	_field(164, "Seri", fields["serial_no"])
	# Karar damgası için boş kutu
	draw_rect(Rect2(10, 170, size.x - 20, 54), FADED, false, 1.0)
	# Perforeli koçan
	for x in range(2, int(size.x), 6):
		draw_rect(Rect2(x, edge, 3, 1), INK)
	_text(Vector2(10, edge + 18), "KOÇAN", FADED)
	_text(Vector2(10, edge + 34), str(fields["serial_no"]))
	if form == "Y-9":
		for y in range(4, int(edge), 8):
			draw_rect(Rect2(size.x - 6, y, 2, 4), INK)


func _draw_booklet(place_label: String, place_key: String) -> void:
	_text(Vector2(10, 20), title)
	draw_rect(Rect2(10, 26, size.x - 20, 2), INK)
	draw_rect(Rect2(size.x * 0.5 - 38, 28, 1, size.y - 30), paper.darkened(0.15))
	_draw_portrait(Rect2(12, 38, 70, 84))
	var x := 98.0
	_text(Vector2(x, 46), "Soyadı", FADED)
	_text(Vector2(x + 58, 46), str(fields["last_name"]))
	_text(Vector2(x, 64), "Adı", FADED)
	_text(Vector2(x + 58, 64), str(fields["first_name"]))
	_text(Vector2(x, 82), "Doğum", FADED)
	_text(Vector2(x + 58, 82), str(fields["dob"]))
	_text(Vector2(x, 104), place_label, FADED)
	_text(Vector2(x, 120), str(fields[place_key]))
	if fields.has("valid_until"):
		_text(Vector2(10, size.y - 12), "Geçerlilik", FADED)
		_text(Vector2(98, size.y - 12), str(fields["valid_until"]))
	elif fields.has("country"):
		_text(Vector2(10, size.y - 12), str(fields["country"]))
	_stamp(Vector2(size.x - 38, size.y - 42), "KAYIT")


func _draw_foreign_permit() -> void:
	if form == "KIRMIZI":
		draw_rect(Rect2(0, 0, size.x, 5), Color8(150, 34, 34))
		draw_rect(Rect2(0, 0, 5, size.y), Color8(150, 34, 34))
		_draw_booklet("İzinli istasyon", "permitted_station")
		return
	_text(Vector2(10, 20), title)
	draw_rect(Rect2(10, 26, size.x - 20, 2), INK)
	_text(Vector2(10, 46), "Ülke", FADED)
	_text(Vector2(10, 62), str(fields["country"]))
	_field(84, "Soyadı", fields["last_name"])
	_field(102, "Adı", fields["first_name"])
	_field(120, "Doğum", fields["dob"])
	_text(Vector2(10, 144), "İzinli istasyon", FADED)
	_text(Vector2(10, 160), str(fields["permitted_station"]))
	_stamp(Vector2(size.x - 40, size.y - 34), "GEÇİŞ")


func _draw_ministry_pass() -> void:
	draw_rect(Rect2(5, 30, size.x - 10, size.y - 36), paper.darkened(0.12), false, 1.0)
	_text(Vector2(10, 20), title)
	_wrapped(Vector2(12, 48), str(fields["agency"]))
	_text(Vector2(12, 92), "Sınıf", FADED)
	_text(Vector2(56, 92), str(fields["clearance_class"]))
	_text(Vector2(12, 112), "Geçerlilik", FADED)
	_text(Vector2(12, 128), str(fields["valid_until"]))
	_stamp(Vector2(size.x - 42, size.y - 40), "BAKAN")


func _draw_duty_permit() -> void:
	_text(Vector2(10, 20), title)
	draw_rect(Rect2(10, 26, size.x - 20, 1), INK)
	_text(Vector2(10, 46), "Kurum", FADED)
	_wrapped(Vector2(10, 62), str(fields["agency"]))
	_wrapped(Vector2(10, 100), str(fields["workshop"]))
	_text(Vector2(10, 138), "Tesis kodu", FADED)
	draw_rect(Rect2(10, 144, 90, 22), INK, false, 1.0)
	_text(Vector2(16, 160), str(fields["city_code"]))
	_text(Vector2(10, 190), "Geçerlilik", FADED)
	_text(Vector2(10, 206), str(fields["valid_until"]))
	_stamp(Vector2(size.x - 42, size.y - 42), "SEVK")


func _draw_zone_permit() -> void:
	_text(Vector2(10, 20), title)
	draw_rect(Rect2(10, 26, size.x - 20, 2), INK)
	_field(48, "Bölge", fields["zone_code"])
	draw_rect(Rect2(14, 64, size.x - 28, 58), STAMP, false, 3.0)
	draw_string(FONT, Vector2(14, 106), str(fields["date"]), HORIZONTAL_ALIGNMENT_CENTER, size.x - 28, FONT_SIZE * 2, STAMP)
	_text(Vector2(10, size.y - 12), "Tek gecelik", FADED)


## Vesikalık. portrait_matches false ise şapka yolcununkinden farklıdır.
func _draw_portrait(rect: Rect2) -> void:
	draw_rect(rect, Color8(150, 146, 136))
	var hat := str(visuals.get("hat", ""))
	if not bool(fields.get("portrait_matches", true)):
		hat = "fedora_dark" if not hat.contains("fedora") else "ushanka_grey"
	var skin := Color8(196, 188, 172)
	var dark := Color8(66, 64, 66)
	var c := rect.position + Vector2(rect.size.x * 0.5, 42)
	var half: float = {"head_broad": 16.0, "head_gaunt": 11.0, "head_angular": 13.0}.get(str(visuals.get("head_type", "")), 14.0)
	draw_rect(Rect2(rect.position.x + 6, rect.end.y - 20, rect.size.x - 12, 20), dark)
	draw_rect(Rect2(c.x - 6, c.y + 10, 12, 14), skin.darkened(0.2))
	draw_rect(Rect2(c.x - half, c.y - 16, half * 2, 32), skin)
	draw_rect(Rect2(c.x - 7, c.y - 3, 3, 3), dark)
	draw_rect(Rect2(c.x + 4, c.y - 3, 3, 3), dark)
	draw_rect(Rect2(c.x - 1, c.y + 1, 2, 5), skin.darkened(0.25))
	draw_rect(Rect2(c.x - 5, c.y + 10, 10, 1), dark)
	if str(visuals.get("accessory", "")).contains("glasses"):
		draw_rect(Rect2(c.x - 10, c.y - 5, 8, 7), dark, false, 1.0)
		draw_rect(Rect2(c.x + 2, c.y - 5, 8, 7), dark, false, 1.0)
	if hat.contains("ushanka"):
		draw_rect(Rect2(c.x - half - 4, c.y - 28, half * 2 + 8, 16), dark)
		draw_rect(Rect2(c.x - half - 4, c.y - 14, 6, 22), dark)
		draw_rect(Rect2(c.x + half - 2, c.y - 14, 6, 22), dark)
	elif hat.contains("scarf"):
		draw_rect(Rect2(c.x - half - 3, c.y - 22, half * 2 + 6, 11), dark)
		draw_rect(Rect2(c.x - half - 3, c.y - 14, 5, 32), dark)
		draw_rect(Rect2(c.x + half - 2, c.y - 14, 5, 32), dark)
	elif hat.contains("fedora"):
		draw_rect(Rect2(c.x - half, c.y - 30, half * 2, 14), dark)
		draw_rect(Rect2(c.x - half - 8, c.y - 17, half * 2 + 16, 4), dark)
	elif hat.begins_with("hair") or hat == "":
		draw_rect(Rect2(c.x - half, c.y - 20, half * 2, 7), dark)
	else:
		draw_rect(Rect2(c.x - half - 2, c.y - 23, half * 2 + 6, 9), dark)


## Oyuncunun bastığı kaşe: çift çerçeve, üstte sefer satırı, altta iri karar, yer yer tutmamış mürekkep.
func _draw_decision() -> void:
	var ink: Color = DECISIONS[_decision]["ink"]
	var full := Vector2(DECISION_SIZE)
	var half := full * 0.5
	draw_set_transform(_decision_center, _decision_angle)
	draw_rect(Rect2(-half + Vector2.ONE, full - Vector2(2, 2)), ink, false, 2.0)
	draw_rect(Rect2(-half + Vector2(4.5, 4.5), full - Vector2(9, 9)), ink, false, 1.0)
	draw_string(FONT, Vector2(-half.x, -7), "SEFER 761", HORIZONTAL_ALIGNMENT_CENTER, full.x, FONT_SIZE, ink)
	draw_rect(Rect2(-half.x + 8, -4, full.x - 16, 1), ink)
	draw_string(FONT, Vector2(-half.x, 19), str(DECISIONS[_decision]["text"]), HORIZONTAL_ALIGNMENT_CENTER, full.x, FONT_SIZE * 2, ink)
	var noise := RandomNumberGenerator.new()
	noise.seed = hash(_decision_center)
	for _i in 60:
		draw_rect(Rect2(noise.randf_range(-half.x, half.x - 2), noise.randf_range(-half.y, half.y - 1), noise.randi_range(1, 2), 1), paper)
	draw_set_transform(Vector2.ZERO)


## Mor anilin mühür. Sahte mührü yalnızca UV lambası gösterecek, burada fark çizilmez.
func _stamp(center: Vector2, text: String) -> void:
	var ink := Color(STAMP, STAMP_ALPHA)
	draw_set_transform(center, -0.2)
	draw_arc(Vector2.ZERO, 28, 0, TAU, 28, ink, 2.0)
	draw_arc(Vector2.ZERO, 23, 0, TAU, 28, ink, 1.0)
	draw_string(FONT, Vector2(-24, 5), text, HORIZONTAL_ALIGNMENT_CENTER, 48, FONT_SIZE, ink)
	draw_set_transform(Vector2.ZERO)


func _field(y: float, label: String, value: Variant) -> void:
	_text(Vector2(10, y), label, FADED)
	_text_right(size.x - 10, y, str(value))


func _text(pos: Vector2, text: String, color := INK) -> void:
	draw_string(FONT, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _text_right(right: float, y: float, text: String, color := INK) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_text(Vector2(floorf(right - width), y), text, color)


func _wrapped(pos: Vector2, text: String) -> void:
	draw_multiline_string(FONT, pos, text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 2 * pos.x, FONT_SIZE, 2, INK)
