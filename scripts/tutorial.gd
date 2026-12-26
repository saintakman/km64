class_name DKTutorial
extends CanvasLayer
## Yeni oyunun başında, saatin altında duran öğretici. Her adım oyuncu işi gerçekten yapınca biter; metinler data/tutorial.json içindedir.
## Enter adımı, Backspace öğreticinin tümünü geçer, T gizler ve gösterir. Uzun metin ok tuşlarıyla kayar. Oyuncunun hiçbir hareketini kilitlemez.

const AT := Vector2(22, 76)
const AT_DESK := Vector2(16, 178)      ## masada, belgelerin solunda
const AT_HELD := Vector2(440, 8)       ## elde belge varken sağ üstte
const WIDTH := 176.0
const MARGIN := 8.0
const FONT_SIZE := 11
const HINT_SIZE := 9
const TEXT_TOP := 20.0
const MAX_LINES := 5           ## bundan uzun metin kaydırılır
const LAST_SECONDS := 9.0
const DONE_PAUSE := 0.7        ## biten adım bu kadar süre işaretli kalır

var steps: Array = []
var index := -1                ## -1 kapalı

var _scene: Node3D
var _card: Panel
var _title: Label
var _text: Label
var _count: Label
var _window: Control           ## metnin görünen bölümü
var _hint: Label
var _scrolled := 0             ## üstte kalan satır
var _time := 0.0
var _finished := 0.0
var _turned := 0.0
var _last_yaw := 0.0
var _flags := {}               ## bir kez olmuş olaylar


func start(scene: Node3D, step := 0) -> void:
	_scene = scene
	layer = 6
	steps = JSON.parse_string(FileAccess.get_file_as_string("res://data/tutorial.json"))["steps"]
	_card = DKMenuStyle.glass(self, Rect2(AT, Vector2(WIDTH, 80)))
	_card.self_modulate.a = 0.62
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = DKMenuStyle.label(_card, "", Rect2(MARGIN, 4, 124, 14), DKMenuStyle.WHITE, FONT_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_count = DKMenuStyle.label(_card, "", Rect2(WIDTH - MARGIN - 40, 4, 40, 14), DKMenuStyle.SOFT, FONT_SIZE, HORIZONTAL_ALIGNMENT_RIGHT)
	_window = Control.new()
	_window.position = Vector2(MARGIN, TEXT_TOP)
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_window)
	_hint = DKMenuStyle.label(_card, "", Rect2(MARGIN, 0, WIDTH - MARGIN * 2.0, 12), DKMenuStyle.SOFT, HINT_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_text = DKMenuStyle.label(_window, "", Rect2(0, 0, WIDTH - MARGIN * 2.0, 20), DKMenuStyle.WHITE, FONT_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("line_spacing", -2)
	visible = true
	_scene.boarding.judged.connect(func(_result: String) -> void: _flags["return"] = true)
	_scene.papers.closed.connect(func() -> void: _flags["rules"] = true)
	_scene.questions.asked.connect(func(_id: String) -> void: _flags["question"] = true)
	_scene.desk.stamped.connect(func(_document: DKDeskDocument, _decision: String) -> void: _flags["stamp"] = true)
	_last_yaw = _scene.player.rotation.y
	_go(step)


func stop() -> void:
	index = -1
	visible = false


func current() -> String:
	return steps[index]["id"] if index >= 0 else ""


func toggle() -> void:
	if index >= 0:
		visible = not visible


## Bu adımı yapılmış sayar.
func skip() -> void:
	if index >= 0 and visible:
		_advance()


func skip_all() -> void:
	if index >= 0 and visible:
		stop()


func scroll(lines: int) -> void:
	if index >= 0:
		_scrolled = clampi(_scrolled + lines, 0, maxi(0, _text.get_line_count() - MAX_LINES))
		_fit()


## Kâğıdı metnin gerçek satır sayısına göre keser. Satırlar pencere boyuna göre değişebildiği için her karede bakılır.
func _fit() -> void:
	var lines := _text.get_line_count()
	var line := float(_text.get_line_height() + _text.get_theme_constant("line_spacing"))
	var shown := mini(lines, MAX_LINES)
	_text.size = Vector2(WIDTH - MARGIN * 2.0, lines * line)
	_text.position.y = -_scrolled * line
	_window.size = Vector2(WIDTH - MARGIN * 2.0, shown * line)
	_hint.text = tr("Enter: geç · Backspace: tümünü geç")
	if lines > MAX_LINES:
		_hint.text = tr("Ok tuşları: kaydır") + " (%d/%d)\n" % [_scrolled + shown, lines] + _hint.text
	_hint.position.y = TEXT_TOP + shown * line + 3.0
	var at_desk: bool = _scene.view == _scene.View.DESK
	_card.position = AT if not at_desk else AT_DESK if _scene.desk.held.is_empty() else AT_HELD
	_card.visible = at_desk or _scene.view in [_scene.View.WALK, _scene.View.OUTSIDE]
	_card.size = Vector2(WIDTH, _hint.position.y + (25.0 if lines > MAX_LINES else 13.0) + 4.0)


func _go(to: int) -> void:
	if to >= steps.size():
		stop()
		return
	index = to
	_time = 0.0
	_finished = 0.0
	_title.text = tr(steps[index]["title"])
	_text.text = tr(steps[index]["text"])
	_scrolled = 0
	_count.text = "%d/%d" % [index + 1, steps.size()]
	_fit()
	_card.modulate = Color.WHITE


func _process(delta: float) -> void:
	if index < 0:
		return
	_time += delta
	_fit()
	if _finished > 0.0:
		_finished -= delta
		_card.modulate = Color(0.78, 0.95, 0.76)
		if _finished <= 0.0:
			_advance()
	elif _is_done(current()):
		_finished = DONE_PAUSE


## Oyuncu öne geçtiyse yapılmış adımlar atlanır.
func _advance() -> void:
	var next := index + 1
	while next < steps.size() - 1 and _is_done(steps[next]["id"]):
		next += 1
	_go(next)


func _is_done(id: String) -> bool:
	var at_desk: bool = _scene.view == _scene.View.DESK
	match id:
		"look":
			var yaw: float = _scene.player.rotation.y
			_turned += absf(angle_difference(_last_yaw, yaw))
			_last_yaw = yaw
			return _turned > 1.0 and _time > 2.5
		"letter":
			return _scene.life.flags.has("letter")
		"brake":
			return _scene.station_here() == "TEMRA-2"
		"unload":
			return _scene.station_here() == "TEMRA-2" and _scene.car.is_door_open()
		"sign":
			return _scene.life.phase == "evening"
		"door":
			return _scene.car.is_door_open()
		"desk":
			return at_desk and _scene.desk.active
		"document":
			return not _scene.desk.held.is_empty() or _flags.has("stamp")
		"queue":
			return _scene.boarding.waiting.is_empty() and _scene.boarding.current.is_empty() and not at_desk and _flags.has("return")
		"close":
			return not _scene.car.is_door_open()
		"depart":
			return _scene.drive.speed_kmh > 25.0
		"map":
			return _scene.view == _scene.View.MAP
		"end":
			return _time > LAST_SECONDS
	return _flags.has(id)
