class_name DKTutorial
extends CanvasLayer
## Yeni oyunun başında, sol üstte duran öğretici kâğıdı. Her adım oyuncu işi gerçekten yapınca biter; metinler data/tutorial.json içindedir.
## T gizler ve gösterir. Oyuncunun hiçbir hareketini kilitlemez.

const AT := Vector2(8, 62)
const WIDTH := 208.0
const LAST_SECONDS := 9.0
const DONE_PAUSE := 0.7        ## biten adım bu kadar süre işaretli kalır

var steps: Array = []
var index := -1                ## -1 kapalı

var _scene: Node3D
var _card: Panel
var _title: Label
var _text: Label
var _count: Label
var _time := 0.0
var _finished := 0.0
var _turned := 0.0
var _last_yaw := 0.0
var _flags := {}               ## bir kez olmuş olaylar


func start(scene: Node3D, step := 0) -> void:
	_scene = scene
	layer = 6
	steps = JSON.parse_string(FileAccess.get_file_as_string("res://data/tutorial.json"))["steps"]
	_card = DKMenuStyle.card(self, Rect2(AT, Vector2(WIDTH, 80)))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = DKMenuStyle.label(_card, "", Rect2(10, 6, 150, 14), DKMenuStyle.RED, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_count = DKMenuStyle.label(_card, "", Rect2(WIDTH - 60, 6, 50, 14), DKMenuStyle.FADED, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_RIGHT)
	_text = DKMenuStyle.label(_card, "", Rect2(10, 23, WIDTH - 20, 20), DKMenuStyle.INK, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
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


func _go(to: int) -> void:
	if to >= steps.size():
		stop()
		return
	index = to
	_time = 0.0
	_finished = 0.0
	_title.text = tr(steps[index]["title"])
	_text.text = tr(steps[index]["text"])
	_text.size = Vector2(WIDTH - 20, 0)
	_count.text = "%d/%d" % [index + 1, steps.size()]
	var lines := _text.get_line_count()
	_card.size = Vector2(WIDTH, 32 + lines * _text.get_line_height())
	_card.modulate = Color.WHITE


func _process(delta: float) -> void:
	if index < 0:
		return
	_time += delta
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
		"brake":
			return _scene.station_here() != ""
		"stand":
			return not _scene.player.seated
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
