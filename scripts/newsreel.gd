class_name DKNewsreel
extends CanvasLayer
## Yeni oyunun açılış filmi: tüplü televizyon karlanarak açılır, memurun evi ve görev emri, devletin renkli filmi, sonra gerçek gar.
## Ev ve devletin ülkesi kendi dünyasında çekilir (DKFilmSet); yalnızca son çekim oyunun kendi sahnesidir.
## Metin, kadraj ve süreler data/newsreel.json içindedir. Boşluk ya da Esc atlar.

signal finished

const DATA := "res://data/newsreel.json"
const MUSIC := preload("res://assets/audio/music/sinematik.ogg")
const HOME_MUSIC := preload("res://assets/audio/radio/gimnopedi.ogg")
const FRAME := Rect2(80, 0, 480, 360)      ## 4:3 kadraj
const LETTERS_PER_SECOND := 34.0
const LONGEST_FRAME := 0.1                 ## takılan bir kare yazıyı ve çekimi yutmasın
const PAPER := Color(0.93, 0.92, 0.86)
const LOOKS := {"static": 0, "home": 1, "land": 2, "real": 3}
const ORDER_SIZE := 12         ## görev emrinin daktilo boyu
const LINE := 21.0                         ## görev emrinin satır aralığı

static var requested := false              ## ana menüden "Yeni oyun" seçildi

var shots: Array = []
var index := -1
var ready_to_roll := false                 ## plato kuruldu

var _scene: Node3D
var _stage := SubViewport.new()
var _set: DKFilmSet
var _picture := TextureRect.new()
var _camera := Camera3D.new()              ## platonun kamerası
var _real_camera := Camera3D.new()
var _time := 0.0
var _clock := 0.0
var _film := ColorRect.new()
var _card := Control.new()
var _text: Label
var _skip: Label
var _music := AudioStreamPlayer.new()
var _quiet := AudioStreamPlayer.new()      ## evdeki sahnelerin sakin müziği
var _hiss := AudioStreamPlayer.new()
var _knock := AudioStreamPlayer.new()
var _material := ShaderMaterial.new()
var _done := false


func play(scene: Node3D) -> void:
	_scene = scene
	layer = 9
	shots = JSON.parse_string(FileAccess.get_file_as_string(DATA))["shots"]
	_stage.size = Vector2i(960, 720)
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_2X
	add_child(_stage)
	for camera in [_camera, _real_camera]:
		camera.near = 0.05
		camera.far = 420.0
	_stage.add_child(_camera)
	scene.add_child(_real_camera)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE      # dokudan önce: yoksa kutu dokunun boyuna büyür
	_picture.texture = _stage.get_texture()
	_picture.position = FRAME.position
	_picture.size = FRAME.size
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_card.size = Vector2(640, 360)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	_text = DKMenuStyle.label(self, "", Rect2(104, 300, 432, 50), PAPER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_text.add_theme_constant_override("outline_size", 4)
	# Film perdesi yazının da üstündedir: tüpün çizgileri yazıya da geçer
	_material.shader = preload("res://scripts/newsreel.gdshader")
	_film.material = _material
	_film.size = Vector2(640, 360)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_film)
	_skip = DKMenuStyle.label(self, "Boşluk", Rect2(562, 340, 76, 14), Color(0.45, 0.45, 0.45))
	for sound in [[_music, MUSIC, -2.0], [_quiet, HOME_MUSIC, -13.0]]:
		sound[0].stream = sound[1]
		sound[0].volume_db = sound[2]
		sound[0].bus = DKSettings.MUSIC_BUS
		add_child(sound[0])
	_hiss.stream = DKPlaceholderSounds.tube()
	_hiss.volume_db = -15.0
	add_child(_hiss)
	_knock.stream = DKPlaceholderSounds.knock()
	add_child(_knock)
	_set = DKFilmSet.new(scene.data)
	_stage.add_child(_set)
	_camera.make_current()
	get_viewport().disable_3d = true
	_next()
	# Plato karlanmanın arkasında kurulur
	await _set.build()
	ready_to_roll = true


func skip() -> void:
	if _done:
		return
	_done = true
	get_viewport().disable_3d = false
	_real_camera.queue_free()
	_stage.queue_free()
	finished.emit()
	var tween := create_tween().set_parallel()
	for sound in [_music, _quiet, _hiss]:
		tween.tween_property(sound, "volume_db", -60.0, 1.2)
	tween.chain().tween_callback(queue_free)
	for part in [_picture, _card, _text, _film, _skip]:
		part.hide()


func _exit_tree() -> void:
	if not _done and is_instance_valid(get_viewport()):
		get_viewport().disable_3d = false


func _process(delta: float) -> void:
	if _done:
		return
	delta = minf(delta, LONGEST_FRAME)
	_clock += delta
	_time += delta
	var shot: Dictionary = shots[index]
	var long := float(shot["seconds"])
	if _time >= long:
		if index == 0 and not ready_to_roll:
			_time = long       # yavaş bilgisayarda karlanma plato bitene kadar sürer
		else:
			_next()
			return
	var ratio := minf(_time / long, 1.0)
	var snowing: bool = shot["set"] == "static"
	_material.set_shader_parameter("clock", _clock)
	_material.set_shader_parameter("cut", clampf(1.0 - _time * 6.0, 0.0, 1.0) if index > 0 else 0.0)
	_material.set_shader_parameter("noise", 1.0 if snowing else clampf(0.55 - _time * 1.6, 0.0, 1.0) if index == 1 else 0.0)
	_material.set_shader_parameter("opening", smoothstep(0.12, 0.5, _time) if index == 0 else 1.0)
	if shot.has("camera"):
		var path: Dictionary = shot["camera"]
		var eased := smoothstep(0.0, 1.0, ratio) * 0.5 + ratio * 0.5
		var origin := DKFilmSet.LAND if shot["set"] == "land" else Vector3.ZERO
		var camera := _real_camera if shot["set"] == "real" else _camera
		camera.look_at_from_position(origin + _point(path["from"]).lerp(_point(path["to"]), eased), origin + _point(path["look_from"]).lerp(_point(path["look_to"]), eased))
	_text.visible_characters = int(_time * LETTERS_PER_SECOND)
	_card.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _done and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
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
	var where: String = shot["set"]
	_text.text = tr(str(shot.get("text", "")))
	_text.visible_characters = 0
	_material.set_shader_parameter("look", LOOKS[where])
	_play_sounds(shot)
	var real := where == "real"
	get_viewport().disable_3d = not real
	_picture.visible = shot.has("camera") and not real
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _picture.visible or not ready_to_roll else SubViewport.UPDATE_DISABLED
	if real:
		_real_camera.fov = float(shot["camera"].get("fov", 45))
		_real_camera.make_current()
	elif shot.has("camera"):
		_camera.fov = float(shot["camera"].get("fov", 45))
		_set.pose(shot)


func _play_sounds(shot: Dictionary) -> void:
	_hiss.stop()
	if shot["set"] == "static":
		_hiss.play()
	match str(shot.get("sound", "")):
		"home":
			_quiet.play()
		"knock":
			_quiet.stop()
			_knock.play()
		"march":
			_quiet.stop()
			_music.play()
		"cut":
			_quiet.stop()
			_music.stop()


func _point(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


## Yazı kartları, görev emri ve altyazının koyu zemini.
func _draw_card() -> void:
	var shot: Dictionary = shots[index]
	if shot.has("camera"):
		_card.draw_rect(Rect2(0, 0, FRAME.position.x, 360), Color.BLACK)
		_card.draw_rect(Rect2(FRAME.end.x, 0, FRAME.position.x, 360), Color.BLACK)
		if shot.has("text"):
			_card.draw_rect(Rect2(FRAME.position.x, 292, FRAME.size.x, 68), Color(0, 0, 0, 0.55))
		return
	_card.draw_rect(Rect2(0, 0, 640, 360), Color.BLACK)
	match str(shot.get("kind", "")):
		"card":
			_draw_title(shot["lines"])
		"order":
			_draw_order(shot)


## Devletin filminin yaldızlı yazı kartı.
func _draw_title(lines: Array) -> void:
	var gold := Color(0.98, 0.8, 0.36)
	_card.draw_rect(FRAME, Color(0.6, 0.08, 0.07))
	for i in 24:
		var a := TAU * (i + _time * 0.12) / 24.0
		_card.draw_colored_polygon(_clip([FRAME.get_center(), FRAME.get_center() + Vector2.from_angle(a) * 420.0, FRAME.get_center() + Vector2.from_angle(a + TAU / 48.0) * 420.0]), Color(0.7, 0.13, 0.1))
	_card.draw_rect(FRAME.grow(-22), gold, false, 2.0)
	_card.draw_rect(FRAME.grow(-27), gold, false, 1.0)
	var y := 124.0
	for line in lines:
		var big: bool = line["size"] == "big"
		if big:
			y += 18.0
		_card.draw_string(DKMenuStyle.BIG, Vector2(FRAME.position.x, y), tr(line["text"]), HORIZONTAL_ALIGNMENT_CENTER, FRAME.size.x, 32 if big else 13, gold if big else PAPER)
		y += 38.0 if big else 24.0


## Memura gelen kâğıt: daktilo satırları sırayla belirir, sonunda damga vurulur.
func _draw_order(shot: Dictionary) -> void:
	_card.draw_rect(FRAME, Color(0.16, 0.12, 0.09))
	var sheet := Rect2(142, 16, 356, 330)
	_card.draw_rect(Rect2(sheet.position + Vector2(5, 6), sheet.size), Color(0, 0, 0, 0.4))
	_card.draw_rect(sheet, Color(0.88, 0.84, 0.72))
	_card.draw_rect(sheet.grow(-8), Color(0.4, 0.34, 0.26), false, 1.0)
	var ink := Color(0.13, 0.12, 0.11)
	_card.draw_string(DKType.TYPED_BOLD, Vector2(sheet.position.x, 50), tr(shot["title"]), HORIZONTAL_ALIGNMENT_CENTER, sheet.size.x, 24, ink)
	_card.draw_string(DKType.TYPED, Vector2(sheet.position.x, 68), tr(shot["office"]), HORIZONTAL_ALIGNMENT_CENTER, sheet.size.x, 11, Color(0.4, 0.34, 0.26))
	_card.draw_line(Vector2(sheet.position.x + 24, 78), Vector2(sheet.end.x - 24, 78), ink, 1.0)
	var letters := int(_time * 40.0)
	var y := 98.0
	for i in shot["body"].size():
		var words: String = tr(shot["body"][i])
		if letters <= 0:
			break
		var box := _wrap(words.left(letters), sheet.size.x - 56.0)
		for line in box:
			_card.draw_string(DKType.TYPED, Vector2(sheet.position.x + 28, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, ORDER_SIZE, ink)
			y += LINE - 4.0
		y += 7.0
		letters -= words.length()
	var hit := _time - float(shot["stamp_at"])
	if hit > 0.0:
		var size := 1.0 + maxf(0.0, 0.16 - hit) * 5.0
		_card.draw_set_transform(Vector2(400, 300), -0.14, Vector2.ONE * size)
		var red := Color(0.72, 0.1, 0.08, 0.85)
		_card.draw_rect(Rect2(-74, -19, 148, 38), red, false, 3.0)
		_card.draw_string(DKType.SIGN, Vector2(-74, 8), tr(shot["stamp"]), HORIZONTAL_ALIGNMENT_CENTER, 148, 20, red)
		_card.draw_set_transform(Vector2.ZERO)


func _wrap(words: String, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in words.split(" "):
		var longer := word if line == "" else line + " " + word
		if DKType.TYPED.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, ORDER_SIZE).x > wide and line != "":
			out.append(line)
			line = word
		else:
			line = longer
	out.append(line)
	return out


func _clip(points: Array) -> PackedVector2Array:
	var parts := Geometry2D.intersect_polygons(PackedVector2Array(points), PackedVector2Array([FRAME.position, Vector2(FRAME.end.x, 0), FRAME.end, Vector2(FRAME.position.x, 360)]))
	return parts[0] if not parts.is_empty() else PackedVector2Array([Vector2.ZERO, Vector2(0, 1), Vector2(1, 0)])
