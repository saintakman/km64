class_name DKSaveCard
extends Panel
## Kayıt yuvaları. Yatakta kaydetmek, menülerde yüklemek için açılır.
## Dolu yuvanın üstüne yazmak ve oyunun içinden yüklemek ikinci bir tık ister.

signal picked(slot: String)
signal closed

const SIZE := Vector2(320, 216)
const ROW := 36.0
const LINE := 24.0               ## hat çizgisi
const TEXT := 42.0               ## yazıların solu

var scaled := 1.0
var saving := false
var ask_first := false            ## yüklerken de onay iste (oyun sürüyor)

var _rows := {}                   ## yuva -> {"button", "name", "place", "time"}
var _asked := ""
var _track := DKLineTrack.new()   ## her yuva hatta bir duraktır
var _title: Label
var _note: Label
var _back: Button


## small: Esc menüsündeki camsız, küçük hâli.
static func create(parent: Node, at: Vector2, small := false) -> DKSaveCard:
	var card := DKSaveCard.new()
	card.position = at
	card.scaled = 0.55 if small else 1.0
	card.size = SIZE * card.scaled
	card.visible = false
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if small else DKMenuStyle.glass_box())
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
	var empty: Array = []
	for slot in _rows:
		var index := DKSaveSlots.SLOTS.find(slot)
		var record := DKSaveSlots.read(slot)
		var words := DKSaveSlots.describe(record)
		if record.is_empty():
			empty.append(index)
		var row: Dictionary = _rows[slot]
		row["name"].text = DKSaveSlots.title(slot)
		row["place"].text = words[0]
		row["time"].text = words[1]
		var button: Button = row["button"]
		button.disabled = slot == DKSaveSlots.AUTO if saving else record.is_empty()
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		for part in ["name", "place"]:
			row[part].add_theme_color_override("font_color", Color(1, 1, 1, 0.45) if button.disabled else DKMenuStyle.WHITE)
	_track.faint = empty
	_track.dashed = empty
	_track.filled = range(DKSaveSlots.SLOTS.size()).filter(func(i: int) -> bool: return not empty.has(i))


func _ask(slot: String) -> void:
	_asked = slot
	if slot == "":
		_note.text = "Otomatik kayıt her yeni garda yenilenir." if saving else ""
	else:
		_note.text = "Üstüne yazmak için yeniden tıkla." if saving else "Kayıttan sonraki ilerleme silinir. Yeniden tıkla."


func _build() -> void:
	_title = DKMenuStyle.words(self, "", _at(TEXT, 6, 260, 24), _type(19))
	add_child(_track)
	var wide := SIZE.x - TEXT - 16
	var y := 34.0
	var stops: Array = []
	for slot in DKSaveSlots.SLOTS:
		stops.append(Vector2(LINE, y + 9.0) * scaled)
		_track.stops = stops
		var button := DKMenuStyle.stop(self, _track, stops.size() - 1, "", _at(TEXT, y, wide, ROW - 3), _type(13))
		button.pressed.connect(press.bind(slot))
		var row := {"button": button}
		row["name"] = DKMenuStyle.words(button, "", _at(0, 1, 130, 14), _type(13))
		row["time"] = DKMenuStyle.words(button, "", _at(wide - 148, 1, 148, 14), _type(13), HORIZONTAL_ALIGNMENT_RIGHT, DKMenuStyle.SOFT)
		row["place"] = DKMenuStyle.words(button, "", _at(0, 16, wide, 14), _type(11), HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.SOFT)
		for part in ["name", "time", "place"]:
			row[part].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_rows[slot] = row
		y += ROW
	_note = DKMenuStyle.words(self, "", _at(TEXT, 179, 270, 14), _type(11), HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.ROSE)
	_back = DKMenuStyle.link(self, "Geri", _at(TEXT, 196, 60, 18), _type(13), HORIZONTAL_ALIGNMENT_LEFT)
	_back.pressed.connect(close)


func _at(x: float, y: float, wide: float, tall: float) -> Rect2:
	return Rect2(x * scaled, y * scaled, wide * scaled, tall * scaled)


func _type(font_size: int) -> int:
	return maxi(roundi(font_size * scaled), 7)
