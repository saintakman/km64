class_name DKRouteChart
extends Control
## Kuzey Hattı'nın resmî şeması (docs/KM64_hat_semasi.svg düzeni): dört sıralı kıvrımlı hat, trenin yeri ve oyuncunun işaretleri.
## Resmî haritadır: paslı yan hattı, Km 64 Yerleşkesi'ni ve isteğe bağlı durakları göstermez.

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const CHART_SIZE := Vector2i(640, 360)
const LEFT := 50.0
const RIGHT := 590.0
const BEND := 26.0
const ROWS := [
	{"y": 74.0, "name": "BOZKIR", "from": 0.0, "to": 108.0, "band": Color8(228, 220, 195), "name_x": 150.0},
	{"y": 140.0, "name": "TAYGA", "from": 108.0, "to": 231.0, "band": Color8(205, 216, 192), "name_x": 420.0},
	{"y": 206.0, "name": "DAĞ GEÇİTLERİ", "from": 231.0, "to": 305.0, "band": Color8(208, 209, 206), "name_x": 150.0},
	{"y": 272.0, "name": "KAPALI BÖLGE", "from": 305.0, "to": 362.0, "band": Color8(222, 202, 192), "name_x": 400.0},
]
const PAPER := Color8(238, 231, 214)
const INK := Color8(42, 41, 38)
const FADED := Color8(110, 106, 97)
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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), INK, false, 2.0)
	_text("KUZEY HATTI · SEFER 761 · RESMÎ HAT ŞEMASI", Vector2(16, 28), INK)
	draw_string(FONT, Vector2(size.x - 216, 28), corner_text, HORIZONTAL_ALIGNMENT_RIGHT, 200, 16, TRAIN)
	for row in ROWS:
		draw_rect(Rect2(14, row["y"] - 30, size.x - 28, 58), row["band"])
		_text(row["name"], Vector2(row["name_x"], row["y"] - 12), FADED)
	if data == null:
		return
	_draw_slow_zones()
	_draw_line()
	for place in data.route_map["trackside_settlements"]:
		var at := point_at(place["km"])
		draw_line(at + Vector2(0, 4), at + Vector2(0, 9), INK, 1.0)
		_centered(place["name"], at + Vector2(0, 23), FADED)
	for station in data.route_map["stations"]:
		_draw_station(station)
	if footer != "":
		_centered(footer, Vector2(size.x * 0.5, 332), FADED)
	for mark in marks.items:
		draw_mark(self, mark["kind"], mark["at"])
	_draw_train()


func _draw_line() -> void:
	var path := PackedVector2Array()
	for i in ROWS.size():
		var forward := i % 2 == 0
		var y: float = ROWS[i]["y"]
		path.append(Vector2(LEFT if forward else RIGHT, y))
		path.append(Vector2(RIGHT if forward else LEFT, y))
		if i < ROWS.size() - 1:
			var gap: float = ROWS[i + 1]["y"] - y
			for step in range(1, 12):
				var angle := PI * step / 12.0
				path.append(Vector2((RIGHT if forward else LEFT) + (1 if forward else -1) * sin(angle) * BEND, y + gap * 0.5 * (1.0 - cos(angle))))
	draw_polyline(path, INK, 5.0)
	draw_polyline(path, PAPER, 1.0)


func _draw_slow_zones() -> void:
	for zone in data.route_map["slow_zones"]:
		var a := point_at(zone["km_range"][0])
		var b := point_at(zone["km_range"][1])
		var from := minf(a.x, b.x)
		var to := maxf(a.x, b.x)
		var x := from - 6.0
		while x <= to:
			draw_line(Vector2(x, a.y + 9), Vector2(x + 8, a.y - 9), FADED, 1.0)
			x += 5.0
		# Uzun bölgede yazı altına ortalanır, kısa bölgede köy adına değmesin diye sağına geçer
		var left := (from + to) * 0.5 - 36.0 if to - from > 80.0 else to + 6.0
		_text("en çok %d" % int(zone["limit_kmh"]), Vector2(left, a.y + 23), FADED)


func _draw_station(station: Dictionary) -> void:
	var at := point_at(station["km"])
	var stops := calls.has(station["code"])
	draw_circle(at, 7.0, INK)
	draw_circle(at, 4.0, INK if stops else PAPER)
	var text := "%s %d" % [station["code"], int(station["km"])]
	var width := text.length() * 8.0
	_text(text, Vector2(clampf(at.x - width * 0.5, 18.0, size.x - 18.0 - width), at.y - 12), INK)


func _draw_train() -> void:
	var at := point_at(km)
	var row := 0
	while row < ROWS.size() - 1 and km > ROWS[row]["to"]:
		row += 1
	var ahead := 1.0 if row % 2 == 0 else -1.0
	draw_circle(at, 11.0, Color(TRAIN, 0.3))
	draw_colored_polygon(PackedVector2Array([at + Vector2(9 * ahead, 0), at + Vector2(-7 * ahead, -7), at + Vector2(-7 * ahead, 7)]), TRAIN)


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
				canvas.draw_string(FONT, (at + Vector2(-4, 6)).round() + nudge, sign_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
			canvas.draw_arc(at, 9.0, 0.0, TAU, 20, color, 1.0)


func _text(text: String, at: Vector2, color: Color) -> void:
	draw_string(FONT, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)


func _centered(text: String, at: Vector2, color: Color) -> void:
	_text(text, at - Vector2(text.length() * 4.0, 0), color)
