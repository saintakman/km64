class_name DKPauseMenu
extends CanvasLayer
## Esc menüsü. Açıkken oyunun tamamı durur: tren, saat, yolcular ve sesler.
## Ses, fare hızı ve tam ekran ayarı bilgisayarda saklanır (user://settings.cfg).

signal restart_requested

const FONT := preload("res://assets/fonts/unifont-latin.otf")
const SETTINGS := "user://settings.cfg"
const WARNING := "Kayıt sistemi henüz yok, ilerleme silinir."
const PAPER := Color8(238, 231, 214)
const INK := Color8(42, 41, 38)
const RED := Color8(172, 30, 28)

var volume := 80               ## yüzde
var mouse_speed := 100         ## yüzde
var fullscreen := false

var _player: DKPlayerController
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _buttons: Dictionary = {}
var _asked := ""               ## onay bekleyen düğme
var _note := Label.new()


func setup(player: DKPlayerController) -> void:
	_player = player
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	_load()
	_apply()


func open() -> void:
	if visible:
		return
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ask("")
	visible = true
	get_tree().paused = true
	_buttons["resume"].grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before
	_save()


func press(id: String) -> void:
	match id:
		"resume":
			close()
		"volume":
			volume = (volume + 20) % 120
		"mouse":
			mouse_speed = mouse_speed + 25 if mouse_speed < 200 else 50
		"fullscreen":
			fullscreen = not fullscreen
		"restart", "quit":
			if _asked != id:
				_ask(id)
				return
			close()
			if id == "quit":
				get_tree().quit()
			else:
				restart_requested.emit()
	_ask("")
	_apply()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _exit_tree() -> void:
	get_tree().paused = false


func _ask(id: String) -> void:
	_asked = id
	_note.text = WARNING if id != "" else ""
	_refresh()


func _refresh() -> void:
	_buttons["resume"].text = "Devam et"
	_buttons["volume"].text = "Ses: %s" % ("kapalı" if volume == 0 else "%%%d" % volume)
	_buttons["mouse"].text = "Fare hızı: %%%d" % mouse_speed
	_buttons["fullscreen"].text = "Tam ekran: %s" % ("açık" if fullscreen else "kapalı")
	_buttons["restart"].text = "Emin misin? Tıkla" if _asked == "restart" else "Günü baştan başlat"
	_buttons["quit"].text = "Emin misin? Tıkla" if _asked == "quit" else "Oyundan çık"


func _apply() -> void:
	AudioServer.set_bus_volume_linear(0, volume / 80.0)
	_player.look_scale = mouse_speed / 100.0
	var mode := DisplayServer.window_get_mode()
	if fullscreen != (mode == DisplayServer.WINDOW_MODE_FULLSCREEN):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_refresh()


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		volume = clampi(int(file.get_value("settings", "volume", volume)), 0, 100)
		mouse_speed = clampi(int(file.get_value("settings", "mouse_speed", mouse_speed)), 50, 200)
		fullscreen = bool(file.get_value("settings", "fullscreen", fullscreen))


func _save() -> void:
	var file := ConfigFile.new()
	file.load(SETTINGS)
	file.set_value("settings", "volume", volume)
	file.set_value("settings", "mouse_speed", mouse_speed)
	file.set_value("settings", "fullscreen", fullscreen)
	file.save(SETTINGS)


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var card := Panel.new()
	card.position = Vector2(200, 34)
	card.size = Vector2(240, 286)
	card.add_theme_stylebox_override("panel", _box(PAPER, INK, 2))
	add_child(card)
	_label(card, "KM 64", 32, Rect2(0, 10, 240, 36), INK)
	_label(card, "v%s" % ProjectSettings.get_setting("application/config/version"), 16, Rect2(180, 20, 56, 18), RED)
	_label(card, "MOLA · SEFER 761 BEKLİYOR", 16, Rect2(0, 46, 240, 18), RED)
	var y := 74.0
	for id in ["resume", "volume", "mouse", "fullscreen", "restart", "quit"]:
		var button := Button.new()
		button.position = Vector2(20, y)
		button.size = Vector2(200, 28)
		button.add_theme_font_override("font", FONT)
		button.add_theme_font_size_override("font_size", 16)
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, INK)
		button.add_theme_stylebox_override("normal", _box(PAPER, INK, 1))
		button.add_theme_stylebox_override("hover", _box(Color8(214, 204, 178), INK, 1))
		button.add_theme_stylebox_override("pressed", _box(Color8(196, 184, 154), INK, 1))
		button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, RED, 2))
		button.pressed.connect(press.bind(id))
		card.add_child(button)
		_buttons[id] = button
		y += 34.0
	_note.position = Vector2(0, 326)
	_note.size = Vector2(640, 18)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_override("font", FONT)
	_note.add_theme_font_size_override("font_size", 16)
	add_child(_note)


func _label(parent: Control, text: String, font_size: int, rect: Rect2, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	return box
