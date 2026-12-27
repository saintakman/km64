class_name DKSettingsCard
extends Panel
## Ayarlar. Her satırda eksi ve artı vardır; değişiklik hemen uygulanır, kapanınca saklanır.

signal changed
signal closed

const SIZE := Vector2(300, 222)
const EDGE := 24.0

var scaled := 1.0

var _values := {}
var _back: Button


## small: Esc menüsündeki camsız, küçük hâli.
static func create(parent: Node, at: Vector2, small := false) -> DKSettingsCard:
	var card := DKSettingsCard.new()
	card.position = at
	card.scaled = 0.55 if small else 1.0
	card.size = SIZE * card.scaled
	card.visible = false
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if small else DKMenuStyle.glass_box())
	parent.add_child(card)
	card._build()
	return card


func open() -> void:
	visible = true
	_refresh()
	_back.grab_focus()


func close() -> void:
	if visible:
		visible = false
		DKSettings.save()
		closed.emit()


func step(id: String, direction: int) -> void:
	DKSettings.step(id, direction)
	_refresh()
	changed.emit()


func _build() -> void:
	DKMenuStyle.words(self, "Ayarlar", _at(EDGE, 10, 200, 24), _type(19))
	var y := 42.0
	for id in DKSettings.ORDER:
		DKMenuStyle.words(self, DKSettings.NAMES[id], _at(EDGE, y, 124, 20), _type(13))
		DKMenuStyle.link(self, "−", _at(152, y - 2.0, 24, 20), _type(16)).pressed.connect(step.bind(id, -1))
		_values[id] = DKMenuStyle.words(self, "", _at(176, y, 76, 20), _type(13), HORIZONTAL_ALIGNMENT_CENTER)
		_values[id].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DKMenuStyle.link(self, "+", _at(252, y - 2.0, 24, 20), _type(16)).pressed.connect(step.bind(id, 1))
		y += 22.0
	_back = DKMenuStyle.link(self, "Geri", _at(EDGE, 197, 60, 20), _type(13), HORIZONTAL_ALIGNMENT_LEFT)
	_back.pressed.connect(close)


func _at(x: float, y: float, wide: float, tall: float) -> Rect2:
	return Rect2(x * scaled, y * scaled, wide * scaled, tall * scaled)


func _type(font_size: int) -> int:
	return roundi(font_size * scaled)


func _refresh() -> void:
	for id in _values:
		_values[id].text = DKSettings.value_text(id)
