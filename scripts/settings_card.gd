class_name DKSettingsCard
extends Panel
## Ayarlar kâğıdı. Her satırda eksi ve artı düğmesi vardır; değişiklik hemen uygulanır, kapanınca saklanır.

signal changed
signal closed

const SIZE := Vector2(300, 247)

var _values := {}
var _names := {}
var _back: Button


static func create(parent: Node, at: Vector2) -> DKSettingsCard:
	var card := DKSettingsCard.new()
	card.position = at
	card.size = SIZE
	card.visible = false
	card.add_theme_stylebox_override("panel", DKMenuStyle.box(DKMenuStyle.PAPER, DKMenuStyle.INK, 2, DKMenuStyle.CARD_CORNER))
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
	DKMenuStyle.label(self, "AYARLAR", Rect2(0, 8, SIZE.x, 16), DKMenuStyle.RED)
	var y := 32.0
	for id in DKSettings.ORDER:
		DKMenuStyle.label(self, DKSettings.NAMES[id], Rect2(16, y + 3, 120, 16), DKMenuStyle.INK, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
		DKMenuStyle.button(self, "<", Rect2(140, y, 24, 20)).pressed.connect(step.bind(id, -1))
		_values[id] = DKMenuStyle.label(self, "", Rect2(168, y + 3, 88, 16))
		_values[id].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		DKMenuStyle.button(self, ">", Rect2(260, y, 24, 20)).pressed.connect(step.bind(id, 1))
		y += 25.0
	_back = DKMenuStyle.button(self, "Geri", Rect2(100, 215, 100, 22))
	_back.pressed.connect(close)


func _refresh() -> void:
	for id in _values:
		_values[id].text = DKSettings.value_text(id)
