class_name DKPauseMenu
extends CanvasLayer
## Esc menüsü. Açıkken oyunun tamamı durur: tren, saat, yolcular ve sesler.

signal restart_requested
signal load_requested(slot: String)

const TITLE := "res://scenes/Title.tscn"
const WARNING := "Son kayıttan sonraki ilerleme silinir."
const LABELS := {
	"resume": "Devam et", "load": "Kayıt yükle", "settings": "Ayarlar", "restart": "Günü baştan başlat", "title": "Ana menüye dön", "quit": "Oyundan çık"}

var settings: DKSettingsCard
var saves: DKSaveCard

var _player: DKPlayerController
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _buttons: Dictionary = {}
var _asked := ""               ## onay bekleyen düğme
var _note: Label
var _card: Panel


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
	_buttons["load"].disabled = DKSaveSlots.latest() == ""
	visible = true
	get_tree().paused = true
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


func _apply() -> void:
	_player.look_scale = DKSettings.values["mouse_speed"] / 100.0
	_player.camera.fov = DKSettings.values["fov"]


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_card = DKMenuStyle.card(self, Rect2(220, 36, 200, 262))
	DKMenuStyle.label(_card, "KM 64", Rect2(0, 10, 200, 36), DKMenuStyle.INK, 32)
	DKMenuStyle.label(_card, "MOLA · SEFER 761 BEKLİYOR", Rect2(0, 48, 200, 16), DKMenuStyle.RED)
	var y := 74.0
	for id in LABELS:
		var button := DKMenuStyle.button(_card, LABELS[id], Rect2(20, y, 160, 24))
		button.pressed.connect(press.bind(id))
		_buttons[id] = button
		y += 30.0
	settings = DKSettingsCard.create(self, Vector2(170, 64))
	settings.changed.connect(_apply)
	settings.closed.connect(func() -> void:
		_card.visible = true
		if visible:
			_buttons["settings"].grab_focus())
	saves = DKSaveCard.create(self, Vector2(160, 72))
	saves.ask_first = true
	saves.picked.connect(func(slot: String) -> void:
		close()
		load_requested.emit(slot))
	saves.closed.connect(func() -> void:
		_card.visible = true
		if visible:
			_buttons["load"].grab_focus())
	_note = DKMenuStyle.label(self, "", Rect2(0, 304, 640, 16), DKMenuStyle.PAPER)
