class_name DKNewsreel
extends CanvasLayer
## Yeni oyunun başındaki siyah-beyaz haber filmi: dünya, devlet ve memurun görevi, devletin ağzından.
## Görüntüler oyunun kendi sahnesinden canlı çekilir, metin ve kadrajlar data/newsreel.json içindedir. Boşluk ya da Esc atlar.

signal finished

const DATA := "res://data/newsreel.json"
const MUSIC := preload("res://assets/audio/music/sinematik.ogg")
const FRAME := Rect2(80, 0, 480, 360)      ## 4:3 kadraj
const LETTERS_PER_SECOND := 34.0
const PAPER := Color(0.9, 0.9, 0.88)

static var requested := false              ## ana menüden "Yeni oyun" seçildi

var shots: Array = []
var index := -1

var _scene: Node3D
var _camera := Camera3D.new()
var _time := 0.0
var _film := ColorRect.new()
var _card := Control.new()
var _text: Label
var _skip: Label
var _music := AudioStreamPlayer.new()
var _material := ShaderMaterial.new()
var _done := false


func play(scene: Node3D) -> void:
	_scene = scene
	layer = 9
	shots = JSON.parse_string(FileAccess.get_file_as_string(DATA))["shots"]
	_camera.near = 0.1
	_camera.far = 400.0
	scene.add_child(_camera)
	_card.size = Vector2(640, 360)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	_text = DKMenuStyle.label(self, "", Rect2(100, 300, 440, 50), PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_text.add_theme_constant_override("outline_size", 4)
	# Film perdesi yazının da üstündedir: çizik ve titreme yazıya da geçer
	_material.shader = preload("res://scripts/newsreel.gdshader")
	_film.material = _material
	_film.size = Vector2(640, 360)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_film)
	_skip = DKMenuStyle.label(self, "Boşluk", Rect2(562, 340, 76, 14), Color(0.45, 0.45, 0.45))
	_music.stream = MUSIC
	_music.bus = DKSettings.MUSIC_BUS
	add_child(_music)
	_music.play()
	_camera.make_current()
	_next()


func skip() -> void:
	if _done:
		return
	_done = true
	_camera.queue_free()
	finished.emit()
	var tween := create_tween()
	tween.tween_property(_music, "volume_db", -50.0, 1.5)
	tween.tween_callback(queue_free)
	_card.hide()
	_text.hide()
	_film.hide()
	_skip.hide()


func _process(delta: float) -> void:
	if _done:
		return
	_time += delta
	var shot: Dictionary = shots[index]
	if _time >= float(shot["seconds"]):
		_next()
		return
	var ratio := _time / float(shot["seconds"])
	_material.set_shader_parameter("clock", Time.get_ticks_msec() / 1000.0)
	_material.set_shader_parameter("cut", clampf(1.0 - _time * 7.0, 0.0, 1.0))
	if shot.has("camera"):
		var path: Dictionary = shot["camera"]
		_camera.look_at_from_position(_point(path["from"]).lerp(_point(path["to"]), ratio), _point(path["look_from"]).lerp(_point(path["look_to"]), ratio))
	_text.visible_characters = int(_time * LETTERS_PER_SECOND)
	_card.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		skip()


func _next() -> void:
	index += 1
	_time = 0.0
	if index >= shots.size():
		index = shots.size() - 1
		skip()
		return
	var shot: Dictionary = shots[index]
	_text.text = tr(str(shot.get("text", "")))
	_text.visible_characters = 0
	if shot.has("camera"):
		_camera.fov = float(shot["camera"].get("fov", 45))
		_scene.pose_for_film(shot)


func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


## Yazı kartları ve geri sayım. Çekim varken yalnızca kadrajın iki yanı kapatılır.
func _draw_card() -> void:
	var shot: Dictionary = shots[index]
	if shot.has("camera"):
		_card.draw_rect(Rect2(0, 0, FRAME.position.x, 360), Color.BLACK)
		_card.draw_rect(Rect2(FRAME.end.x, 0, FRAME.position.x, 360), Color.BLACK)
		_card.draw_rect(Rect2(FRAME.position.x, 292, FRAME.size.x, 68), Color(0, 0, 0, 0.62))
		return
	_card.draw_rect(Rect2(0, 0, 640, 360), Color.BLACK)
	if shot.get("kind", "") == "countdown":
		_draw_countdown(3 - int(_time), fmod(_time, 1.0))
		return
	_card.draw_rect(FRAME, Color(0.1, 0.1, 0.11))
	_card.draw_rect(FRAME.grow(-14), Color(0.75, 0.75, 0.72), false, 2.0)
	_card.draw_rect(FRAME.grow(-19), Color(0.75, 0.75, 0.72), false, 1.0)
	var y := 118.0
	for line in shot["lines"]:
		var big: bool = line["size"] == "big"
		if big:
			y += 18.0
		var font: Font = DKMenuStyle.BIG if big else DKMenuStyle.SMALL
		_card.draw_string(font, Vector2(FRAME.position.x, y), tr(line["text"]), HORIZONTAL_ALIGNMENT_CENTER, FRAME.size.x, 32 if big else 13, PAPER)
		y += 38.0 if big else 24.0


func _draw_countdown(number: int, turn: float) -> void:
	var center := FRAME.get_center()
	_card.draw_rect(FRAME, Color(0.62, 0.62, 0.6))
	var points := PackedVector2Array([center])
	for i in 25:
		points.append(center + Vector2.UP.rotated(TAU * turn * i / 24.0) * 330.0)
	if turn > 0.02:
		_card.draw_colored_polygon(_clip(points), Color(0.45, 0.45, 0.44))
	for radius in [92.0, 104.0]:
		_card.draw_arc(center, radius, 0, TAU, 48, Color(0.12, 0.12, 0.12), 3.0)
	_card.draw_line(Vector2(FRAME.position.x, center.y), Vector2(FRAME.end.x, center.y), Color(0.12, 0.12, 0.12), 2.0)
	_card.draw_line(Vector2(center.x, 0), Vector2(center.x, 360), Color(0.12, 0.12, 0.12), 2.0)
	_card.draw_string(DKMenuStyle.BIG, center + Vector2(-32, 46), str(maxi(number, 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 128, Color(0.08, 0.08, 0.08))


func _clip(points: PackedVector2Array) -> PackedVector2Array:
	var parts := Geometry2D.intersect_polygons(points, PackedVector2Array([FRAME.position, Vector2(FRAME.end.x, 0), FRAME.end, Vector2(FRAME.position.x, 360)]))
	return parts[0] if not parts.is_empty() else PackedVector2Array([Vector2.ZERO, Vector2(0, 1), Vector2(1, 0)])
