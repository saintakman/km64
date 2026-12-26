class_name DKSettingsCard
extends Panel
## Ayarlar. Her satırda eksi ve artı vardır; değişiklik hemen uygulanır, kapanınca saklanır.

signal changed
signal closed

const SIZE := Vector2(300, 222)
const EDGE := 24.0

var _values := {}
var _back: Button


static func create(parent: Node, at: Vector2) -> DKSettingsCard:
	var card := DKSettingsCard.new()
	card.position = at
	card.size = SIZE
	card.visible = false
	card.add_theme_stylebox_override("panel", DKMenuStyle.glass_box())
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
	DKMenuStyle.words(self, "Ayarlar", Rect2(EDGE, 10, 200, 24), 19)
	var y := 42.0
	for id in DKSettings.ORDER:
		DKMenuStyle.words(self, DKSettings.NAMES[id], Rect2(EDGE, y, 120, 20))
		DKMenuStyle.link(self, "−", Rect2(152, y - 2.0, 24, 20), 16).pressed.connect(step.bind(id, -1))
		_values[id] = DKMenuStyle.words(self, "", Rect2(176, y, 76, 20), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_CENTER)
		_values[id].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DKMenuStyle.link(self, "+", Rect2(252, y - 2.0, 24, 20), 16).pressed.connect(step.bind(id, 1))
		y += 22.0
	_back = DKMenuStyle.link(self, "Geri", Rect2(EDGE, 197, 60, 20), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_back.pressed.connect(close)


func _refresh() -> void:
	for id in _values:
		_values[id].text = DKSettings.value_text(id)
