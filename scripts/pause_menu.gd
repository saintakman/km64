class_name DKPauseMenu
extends CanvasLayer
## Esc menüsü. Açıkken oyunun tamamı durur: tren, saat, yolcular ve sesler.
## Seçenekler hattaki duraklardır, kırmızı tren seçili durağa kayar; ilerlemeyi silebilenler kesik raydadır. Solda saat, gün ve yer durur.

signal restart_requested
signal load_requested(slot: String)

const TITLE := "res://scenes/Title.tscn"
const WARNING := "Son kayıttan sonraki ilerleme silinir."
const LABELS := {
	"resume": "Devam et", "load": "Kayıt yükle", "settings": "Ayarlar", "restart": "Günü baştan başlat", "title": "Ana menüye dön", "quit": "Oyundan çık"}

const LINE := Vector2(312, 116)     ## ilk durak
const PITCH := 22.0

var about := Callable()             ## saat, gün ve yeri verir: {"clock", "day", "place", "saved"}
var settings: DKSettingsCard
var saves: DKSaveCard

var _player: DKPlayerController
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _buttons: Dictionary = {}
var _asked := ""               ## onay bekleyen düğme
var _note: Label
var _card := Control.new()
var _track := DKLineTrack.new()
var _spine := ColorRect.new()      ## ayarlar açıkken durakların yerindeki düz çizgi
var _words := {}


func setup(player: DKPlayerController) -> void:
	_player = player
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	DKSettings.start()
	_build()
	_apply()


func open() -> void:
	if visible:
		return
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ask("")
	var empty := DKSaveSlots.latest() == ""
	_buttons["load"].disabled = empty
	_buttons["load"].focus_mode = Control.FOCUS_NONE if empty else Control.FOCUS_ALL
	_track.faint = [1] if empty else []
	var state: Dictionary = about.call() if about.is_valid() else {}
	for id in _words:
		_words[id].text = state.get(id, "")
	visible = true
	get_tree().paused = true
	_track.go(0, true)
	_buttons["resume"].grab_focus()


func close() -> void:
	if not visible:
		return
	settings.close()
	saves.close()
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before


func press(id: String) -> void:
	match id:
		"resume":
			close()
		"settings":
			_card.visible = false
			_spine.visible = true
			settings.open()
		"load":
			_card.visible = false
			saves.open(false)
		"restart", "title", "quit":
			if _asked != id:
				_ask(id)
				return
			close()
			match id:
				"restart":
					restart_requested.emit()
				"title":
					get_tree().change_scene_to_file(TITLE)
				"quit":
					get_tree().quit()
	_ask("")


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if settings.visible:
			settings.close()
		elif saves.visible:
			saves.close()
		else:
			close()


func _exit_tree() -> void:
	get_tree().paused = false


func _ask(id: String) -> void:
	_asked = id
	_note.text = WARNING if id != "" else ""
	for key in _buttons:
		_buttons[key].text = "Emin misin? Tıkla" if key == id else LABELS[key]
		_buttons[key].tint(DKMenuStyle.ROSE if key == id else DKMenuStyle.SOFT, DKMenuStyle.ROSE if key == id else DKMenuStyle.WHITE)


func _apply() -> void:
	_player.look_scale = DKSettings.values["mouse_speed"] / 100.0
	_player.motion = DKSettings.values["camera_motion"] / 100.0
	_player.camera.fov = DKSettings.values["fov"]


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.027, 0.039, 0.055, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_words["clock"] = DKMenuStyle.words(self, "", Rect2(100, 121, 200, 36), 30, HORIZONTAL_ALIGNMENT_RIGHT)
	_words["day"] = DKMenuStyle.words(self, "", Rect2(100, 158, 201, 11), 7, HORIZONTAL_ALIGNMENT_RIGHT)
	_words["place"] = DKMenuStyle.words(self, "", Rect2(60, 168, 241, 11), 7, HORIZONTAL_ALIGNMENT_RIGHT)
	_words["saved"] = DKMenuStyle.words(self, "", Rect2(100, 178, 201, 11), 7, HORIZONTAL_ALIGNMENT_RIGHT, Color(1, 1, 1, 0.55))
	for id in _words:
		_words[id].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_card.size = Vector2(640, 360)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.add_child(_track)
	_track.stops = range(LABELS.size()).map(func(i: int) -> Vector2: return LINE + Vector2(0, i * PITCH))
	_track.dashed = [3, 4, 5]
	for id in LABELS:
		var i := _buttons.size()
		var button := DKMenuStyle.stop(_card, _track, i, LABELS[id], Rect2(LINE.x + 12, LINE.y + (i - 0.5) * PITCH, 150, PITCH), 8)
		button.pressed.connect(press.bind(id))
		_buttons[id] = button
	_spine.color = Color.WHITE
	_spine.position = LINE - Vector2(0.5, 0)
	_spine.size = Vector2(1, 123)
	_spine.visible = false
	add_child(_spine)
	settings = DKSettingsCard.create(self, LINE - Vector2(1, 0), true)
	settings.changed.connect(_apply)
	settings.closed.connect(func() -> void:
		_card.visible = true
		_spine.visible = false
		if visible:
			_buttons["settings"].grab_focus())
	saves = DKSaveCard.create(self, LINE - Vector2(DKSaveCard.LINE * 0.55, 6), true)
	saves.ask_first = true
	saves.picked.connect(func(slot: String) -> void:
		close()
		load_requested.emit(slot))
	saves.closed.connect(func() -> void:
		_card.visible = true
		if visible:
			_buttons["load"].grab_focus())
	_note = DKMenuStyle.words(_card, "", Rect2(LINE.x + 12, LINE.y + 5 * PITCH + 11, 220, 11), 7, HORIZONTAL_ALIGNMENT_LEFT, DKMenuStyle.ROSE)
