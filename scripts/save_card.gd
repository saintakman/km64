class_name DKSaveCard
extends Panel
## Kayıt yuvaları. Yatakta kaydetmek, menülerde yüklemek için açılır.
## Dolu yuvanın üstüne yazmak ve oyunun içinden yüklemek ikinci bir tık ister.

signal picked(slot: String)
signal closed

const SIZE := Vector2(320, 216)
const ROW := 36.0

var saving := false
var ask_first := false            ## yüklerken de onay iste (oyun sürüyor)

var _rows := {}                   ## yuva -> {"button", "name", "place", "time"}
var _asked := ""
var _title: Label
var _note: Label
var _back: Button


static func create(parent: Node, at: Vector2) -> DKSaveCard:
	var card := DKSaveCard.new()
	card.position = at
	card.size = SIZE
	card.visible = false
	card.add_theme_stylebox_override("panel", DKMenuStyle.glass_box())
	parent.add_child(card)
	card._build()
	return card


func open(to_save: bool) -> void:
	saving = to_save
	visible = true
	_title.text = "Oyunu kaydet" if saving else "Kayıtlı oyunlar"
	_ask("")
	refresh()
	for slot in DKSaveSlots.SLOTS:
		if not _rows[slot]["button"].disabled:
			_rows[slot]["button"].grab_focus()
			return
	_back.grab_focus()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func press(slot: String) -> void:
	if _rows[slot]["button"].disabled:
		return
	var full := not DKSaveSlots.read(slot).is_empty()
	if _asked != slot and full and (saving or ask_first):
		_ask(slot)
		return
	_ask("")
	picked.emit(slot)


func refresh() -> void:
	for slot in _rows:
		var record := DKSaveSlots.read(slot)
		var words := DKSaveSlots.describe(record)
		var row: Dictionary = _rows[slot]
		row["name"].text = DKSaveSlots.title(slot)
		row["place"].text = words[0]
		row["time"].text = words[1]
		var button: Button = row["button"]
		button.disabled = slot == DKSaveSlots.AUTO if saving else record.is_empty()
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		for part in ["name", "place"]:
			row[part].add_theme_color_override("font_color", Color(1, 1, 1, 0.45) if button.disabled else DKMenuStyle.WHITE)


func _ask(slot: String) -> void:
	_asked = slot
	if slot == "":
		_note.text = "Otomatik kayıt her yeni garda yenilenir." if saving else ""
	else:
		_note.text = "Üstüne yazmak için yeniden tıkla." if saving else "Kayıttan sonraki ilerleme silinir. Yeniden tıkla."


func _build() -> void:
	_title = DKMenuStyle.words(self, "", Rect2(20, 6, 280, 24), 19)
	var y := 34.0
	for slot in DKSaveSlots.SLOTS:
		var button := DKMenuStyle.link(self, "", Rect2(12, y, SIZE.x - 24, ROW - 3))
		for state in ["hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, DKMenuStyle.box(Color(1, 1, 1, 0.12), Color.WHITE, 0))
		button.pressed.connect(press.bind(slot))
		var row := {"button": button}
		row["name"] = DKMenuStyle.words(button, "", Rect2(8, 1, 130, 14))
		row["time"] = DKMenuStyle.words(button, "", Rect2(140, 1, 148, 14), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_RIGHT, DKMenuStyle.SOFT)
		row["place"] = DKMenuStyle.words(button, "", Rect2(8, 16, 280, 14), 11)
		for part in ["name", "time", "place"]:
			row[part].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_rows[slot] = row
		y += ROW
	_note = DKMenuStyle.words(self, "", Rect2(20, 179, 280, 14), 11, HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.ROSE)
	_back = DKMenuStyle.link(self, "Geri", Rect2(20, 196, 60, 18), DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	_back.pressed.connect(close)
