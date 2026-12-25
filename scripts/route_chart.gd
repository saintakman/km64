class_name DKRouteChart
extends Control
## Kuzey Hattı'nın resmî şeması (docs/KM64_hat_semasi.svg düzeni): dört sıralı kıvrımlı hat, trenin yeri ve oyuncunun işaretleri.
## Resmî haritadır: paslı yan hattı, Km 64 Yerleşkesi'ni ve isteğe bağlı durakları göstermez.

const FONT := DKType.TEXT
const FONT_SIZE := 13
const TITLE_FONT := DKType.TEXT
const CHART_SIZE := Vector2i(640, 360)
const LEFT := 62.0
const RIGHT := 578.0
const BEND := 24.0
const ROWS := [
	{"y": 84.0, "name": "BOZKIR", "from": 0.0, "to": 108.0},
	{"y": 150.0, "name": "TAYGA", "from": 108.0, "to": 231.0},
	{"y": 216.0, "name": "DAĞ GEÇİTLERİ", "from": 231.0, "to": 305.0},
	{"y": 282.0, "name": "KAPALI BÖLGE", "from": 305.0, "to": 362.0},
]
const PAPER := Color8(240, 234, 218)
const INK := Color8(42, 41, 38)
const FADED := Color8(142, 136, 122)
const FAINT := Color8(214, 206, 186)
const SLOW := Color8(206, 140, 52)
const TRAIN := Color8(190, 30, 24)
const PENCIL := {
	"cross": Color8(176, 30, 28), "circle": Color8(28, 70, 150),
	"question": Color8(28, 70, 150), "alert": Color8(176, 30, 28),
}

var data: DKDataLoader
var marks: DKRouteMarks
var calls: Array = []          ## bu seferde durulan garlar dolu çizilir
var km := 0.0
var corner_text := ""
var footer := ""               ## duvardaki haritanın alt yazısı


func _init() -> void:
	size = Vector2(CHART_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func point_at(at_km: float) -> Vector2:
	for i in ROWS.size():
		var row: Dictionary = ROWS[i]
		if at_km <= row["to"] or i == ROWS.size() - 1:
			var ratio := clampf((at_km - row["from"]) / (row["to"] - row["from"]), 0.0, 1.0)
			return Vector2(lerpf(LEFT, RIGHT, ratio if i % 2 == 0 else 1.0 - ratio), row["y"])
	return Vector2.ZERO


## Nokta hattın üzerindeyse kilometresi, değilse -1.
static func km_near(point: Vector2) -> float:
	for i in ROWS.size():
		var row: Dictionary = ROWS[i]
		if absf(point.y - row["y"]) <= 10.0 and point.x >= LEFT - 4.0 and point.x <= RIGHT + 4.0:
			var ratio := clampf((point.x - LEFT) / (RIGHT - LEFT), 0.0, 1.0)
			return lerpf(row["from"], row["to"], ratio if i % 2 == 0 else 1.0 - ratio)
	return -1.0


## Noktanın üstünde durduğu garın kodu (daire ya da üstündeki ad), değilse "".
func station_at(point: Vector2) -> String:
	for station in data.route_map["stations"]:
		var at := point_at(station["km"])
		var half := maxf(_width(str(station["code"])) * 0.5, 12.0)
		if at.distance_to(point) <= 12.0 or Rect2(clampf(at.x - half, 22.0, size.x - 22.0 - half * 2.0), at.y - 35.0, half * 2.0, 35.0).has_point(point):
			return station["code"]
	return ""


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(6, 6, size.x - 12, size.y - 12), FAINT, false, 1.0)
	draw_string(TITLE_FONT, Vector2(20, 30), tr("KUZEY HATTI"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	_text(tr("Sefer 761 · resmî hat şeması"), Vector2(122, 29), FADED)
	draw_string(FONT, Vector2(size.x - 220, 29), corner_text, HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_SIZE, TRAIN)
	if data == null:
		return
	_draw_line()
	_draw_slow_zones()
	for place in data.route_map["trackside_settlements"]:
		var at := point_at(place["km"])
		draw_circle(at, 2.0, PAPER)
		_centered(place["name"], at + Vector2(0, 18), FADED)
	for station in data.route_map["stations"]:
		_draw_station(station)
	if footer != "":
		_centered(footer, Vector2(size.x * 0.5, 338), FADED)
	for mark in marks.items:
		draw_mark(self, mark["kind"], mark["at"])
	_draw_train()


## İnce tek çizgi; bölge adları iki sıranın arasında, soluk durur.
func _draw_line() -> void:
	var path := PackedVector2Array()
	for i in ROWS.size():
		var forward := i % 2 == 0
		var y: float = ROWS[i]["y"]
		path.append(Vector2(LEFT if forward else RIGHT, y))
		path.append(Vector2(RIGHT if forward else LEFT, y))
		if i < ROWS.size() - 1:
			var gap: float = ROWS[i + 1]["y"] - y
			for step in range(1, 16):
				var angle := PI * step / 16.0
				path.append(Vector2((RIGHT if forward else LEFT) + (1 if forward else -1) * sin(angle) * BEND, y + gap * 0.5 * (1.0 - cos(angle))))
		var words: String = tr(ROWS[i]["name"])
		_centered(words, Vector2(400, y + 37), FAINT.darkened(0.12))
	draw_polyline(path, INK, 3.0, true)


## Yavaş bölge: hattın üstünde turuncu şerit ve hız sınırı.
func _draw_slow_zones() -> void:
	for zone in data.route_map["slow_zones"]:
		var a := point_at(zone["km_range"][0])
		var b := point_at(zone["km_range"][1])
		var from := minf(a.x, b.x)
		var to := maxf(a.x, b.x)
		draw_line(Vector2(from, a.y), Vector2(to, a.y), SLOW, 5.0)
		var limit := str(int(zone["limit_kmh"]))
		_text(limit, Vector2((from + to) * 0.5 - _width(limit) * 0.5, a.y - 7), SLOW.darkened(0.15))


func _draw_station(station: Dictionary) -> void:
	var at := point_at(station["km"])
	var stops := calls.has(station["code"])
	draw_circle(at, 6.0, INK)
	draw_circle(at, 4.0, INK if stops else PAPER)
	var color := INK if stops or calls.is_empty() else FADED
	var title := str(station["code"])
	var x := clampf(at.x - _width(title) * 0.5, 22.0, size.x - 22.0 - _width(title))
	_text(title, Vector2(x, at.y - 23), color)
	var km_text := "Km %d" % int(station["km"])
	_text(km_text, Vector2(x + (_width(title) - _width(km_text)) * 0.5, at.y - 11), FADED)


func _draw_train() -> void:
	var at := point_at(maxf(km, 0.0))
	var row := 0
	while row < ROWS.size() - 1 and km > ROWS[row]["to"]:
		row += 1
	var ahead := 1.0 if row % 2 == 0 else -1.0
	draw_circle(at, 11.0, Color(TRAIN, 0.22))
	draw_colored_polygon(PackedVector2Array([at + Vector2(9 * ahead, 0), at + Vector2(-6 * ahead, -6), at + Vector2(-6 * ahead, 6)]), TRAIN)


static func draw_mark(canvas: CanvasItem, kind: String, at: Vector2) -> void:
	var color: Color = PENCIL[kind]
	match kind:
		"cross":
			canvas.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), color, 3.0)
			canvas.draw_line(at + Vector2(-6, 6), at + Vector2(6, -6), color, 3.0)
		"circle":
			canvas.draw_arc(at, 8.0, 0.0, TAU, 20, color, 3.0)
		_:
			var sign_text := "?" if kind == "question" else "!"
			for nudge in [Vector2.ZERO, Vector2(1, 0)]:
				canvas.draw_string(TITLE_FONT, (at + Vector2(-4, 6)).round() + nudge, sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
			canvas.draw_arc(at, 9.0, 0.0, TAU, 20, color, 1.0)


func _text(text: String, at: Vector2, color: Color) -> void:
	draw_string(FONT, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


static func _width(text: String) -> float:
	return DKType.width(FONT, text, FONT_SIZE)


func _centered(text: String, at: Vector2, color: Color) -> void:
	_text(text, at - Vector2(_width(text) * 0.5, 0), color)
