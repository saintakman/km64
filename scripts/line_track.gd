class_name DKLineTrack
extends Control
## Arayüzün hat çizgisi: içi boş duraklar, aralarında ray ve seçilen durağa kayan kırmızı tren.
## Esc menüsü, ana menü, kayıtlar ve sürüş göstergesi aynı çizgiyi kullanır.
##   track.stops = [Vector2(...), ...]
##   track.dashed = [3, 4]       # bu duraklara giden ray kesik çizilir
##   track.faint = [2]           # boş ya da kapalı durak
##   track.follow(button, 0)     # düğme seçilince tren o durağa gider

const TRAIN := Color8(226, 56, 46)
const HALO := Color8(226, 56, 46, 70)
const FAINT := Color(1, 1, 1, 0.38)
const RADIUS := 2.2
const SPEED := 16.0
const DASH := 2.5

var stops: Array = []:
	set(value):
		stops = value
		queue_redraw()
var dashed: Array = []:
	set(value):
		dashed = value
		queue_redraw()
var faint: Array = []:
	set(value):
		faint = value
		queue_redraw()
var filled: Array = []:
	set(value):
		filled = value
		queue_redraw()
var train := Vector2.INF           ## trenin yeri; INF ise çizilmez

var _goal := Vector2.INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Treni durağa kaydırır; ilk çağrıda ya da now verilirse doğrudan oraya koyar.
func go(index: int, now := false) -> void:
	_goal = stops[index]
	if now or train == Vector2.INF:
		put(_goal)


## Treni çizgide istenen yere koyar.
func put(at: Vector2) -> void:
	if train != at:
		train = at
		queue_redraw()
	_goal = at


## Düğme seçilince ya da üstüne gelince tren onun durağına gider.
func follow(button: Button, index: int) -> void:
	button.focus_entered.connect(go.bind(index))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())


func _process(delta: float) -> void:
	if train != _goal:
		train = train.lerp(_goal, 1.0 - exp(-delta * SPEED))
		if train.distance_to(_goal) < 0.05:
			train = _goal
		queue_redraw()


func _draw() -> void:
	for i in range(1, stops.size()):
		var way: Vector2 = (stops[i] - stops[i - 1]).normalized() * (RADIUS + 0.4)
		if dashed.has(i):
			draw_dashed_line(stops[i - 1] + way, stops[i] - way, Color(1, 1, 1, 0.5), 1.0, DASH, true, true)
		else:
			draw_line(stops[i - 1] + way, stops[i] - way, Color.WHITE, 1.0, true)
	for i in stops.size():
		var color := FAINT if faint.has(i) else Color.WHITE
		if filled.has(i):
			draw_circle(stops[i], RADIUS + 0.4, color, true, -1.0, true)
		else:
			draw_arc(stops[i], RADIUS, 0.0, TAU, 24, color, 1.0, true)
	if train != Vector2.INF:
		draw_circle(train, 4.6, HALO, true, -1.0, true)
		draw_circle(train, 3.0, TRAIN, true, -1.0, true)
