class_name DKTitleScreen
extends Control
## Ana menü: gece treni, oyunun adı, düğmeler ve menü müziği. Motorun açılış resmi (assets/title/acilis.png) bu ekranın
## menüsüz hâlidir, geçiş görünmez. Tren sahnesi arkada yüklenir. Resimler tools/acilis_gorseli.gd ile oyunun içinden çekilir.

const GAME := "res://scenes/TrainTest.tscn"
const MUSIC := preload("res://assets/audio/music/menu.ogg")
const FADE_SECONDS := 1.2
const ENTRIES := {
	"continue": "Devam et", "new": "Yeni oyun", "load": "Kayıtlı oyunlar", "settings": "Ayarlar", "credits": "Emeği geçenler", "quit": "Çıkış"}
const CREDITS := [
	["KM 64", "tantotasto · saintakman"],
	["Menü ve sinematik müziği", "Bu oyun için ElevenLabs Music ile üretildi"],
	["Radyo", "E. Satie (1888), J. S. Bach (1722), üç özgün parça"],
	["Yazı tipleri", "GNU Unifont (SIL OFL 1.1), Cozette (MIT)"],
	["Motor", "Godot Engine (MIT)"],
]

var settings: DKSettingsCard
var credits: Panel
var saves: DKSaveCard

var _buttons := {}
var _menu := Control.new()
var _starting := false
var _asked := false              ## yeni oyun otomatik kaydı silecek, onay bekleniyor
var _note: Label
var _music := AudioStreamPlayer.new()

@onready var _shade: ColorRect = $Shade


func _ready() -> void:
	DKSettings.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	ResourceLoader.load_threaded_request(GAME)
	_music.stream = MUSIC
	_music.stream.loop = true
	_music.bus = DKSettings.MUSIC_BUS
	add_child(_music)
	_music.play()
	_build()
	_menu.modulate.a = 0.0
	create_tween().tween_property(_menu, "modulate:a", 1.0, 0.8)


func press(id: String) -> void:
	if _starting:
		return
	if id != "new":
		_ask(false)
	match id:
		"continue":
			load_slot(DKSaveSlots.latest())
		"new":
			if not _asked and not DKSaveSlots.read(DKSaveSlots.AUTO).is_empty():
				_ask(true)
			else:
				start()
		"load":
			_menu.visible = false
			saves.open(false)
		"settings":
			_menu.visible = false
			settings.open()
		"credits":
			_menu.visible = false
			credits.visible = true
			(credits.get_node("Back") as Button).grab_focus()
		"quit":
			get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if settings.visible:
			settings.close()
		elif saves.visible:
			saves.close()
		elif credits.visible:
			_close_credits()


## Yeni oyun: önce haber filmi, sonra Gün 1'de Korvan'a yanaşan trenin kabini.
func start() -> void:
	DKNewsreel.requested = true
	_leave()


## Kayıtlı oyun: film gösterilmez, tren kaydın kaldığı yerde açılır.
func load_slot(slot: String) -> void:
	DKSaveSlots.pending = DKSaveSlots.read(slot)
	if not DKSaveSlots.pending.is_empty():
		_leave()


func _ask(value: bool) -> void:
	_asked = value
	_buttons["new"].text = "Emin misin? Tıkla" if value else ENTRIES["new"]
	_note.text = "Yeni oyun otomatik kaydın üstüne yazar. Yuvalar kalır." if value else ""


func _leave() -> void:
	_starting = true
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_shade, "color:a", 1.0, FADE_SECONDS)
	tween.parallel().tween_property(_music, "volume_db", -40.0, FADE_SECONDS)
	tween.tween_callback(func() -> void: get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(GAME)))


func _close_credits() -> void:
	credits.visible = false
	_menu.visible = true
	_buttons["credits"].grab_focus()


func _build() -> void:
	_menu.size = Vector2(640, 360)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	var y := 168.0
	for id in ENTRIES:
		var button := _entry(ENTRIES[id], Rect2(36, y, 170, 24))
		button.pressed.connect(press.bind(id))
		_buttons[id] = button
		y += 28.0
	var empty := DKSaveSlots.latest() == ""
	for id in ["continue", "load"]:
		_buttons[id].disabled = empty
		_buttons[id].focus_mode = Control.FOCUS_NONE if empty else Control.FOCUS_ALL
	_buttons["new" if empty else "continue"].grab_focus()
	_note = DKMenuStyle.label(_menu, "", Rect2(216, y - 132, 400, 16), DKMenuStyle.PAPER, DKMenuStyle.SMALL_SIZE, HORIZONTAL_ALIGNMENT_LEFT)
	saves = DKSaveCard.create(self, Vector2(160, 126))
	saves.picked.connect(load_slot)
	saves.closed.connect(func() -> void:
		_menu.visible = true
		_buttons["load"].grab_focus())
	settings = DKSettingsCard.create(self, Vector2(170, 118))
	settings.closed.connect(func() -> void:
		_menu.visible = true
		_buttons["settings"].grab_focus())
	credits = DKMenuStyle.card(self, Rect2(110, 124, 420, 214))
	credits.visible = false
	DKMenuStyle.label(credits, "EMEĞİ GEÇENLER", Rect2(0, 8, 420, 16), DKMenuStyle.RED)
	for i in CREDITS.size():
		DKMenuStyle.label(credits, CREDITS[i][0], Rect2(0, 30 + i * 30, 420, 14), DKMenuStyle.FADED)
		DKMenuStyle.label(credits, CREDITS[i][1], Rect2(0, 43 + i * 30, 420, 14))
	var back := DKMenuStyle.button(credits, "Geri", Rect2(160, 184, 100, 22))
	back.name = "Back"
	back.pressed.connect(_close_credits)
	move_child(_shade, -1)


## Zeminsiz menü satırı. Üstüne gelince ve seçilince solunda kırmızı çizgi belirir.
func _entry(text: String, rect: Rect2) -> Button:
	var button := DKMenuStyle.button(_menu, text, rect)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", DKMenuStyle.BIG)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color8(226, 217, 190))
	button.add_theme_color_override("font_disabled_color", Color8(112, 114, 120))
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color8(255, 246, 220))
	for state in ["normal", "disabled", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.0 if state in ["focus", "disabled", "normal"] else 0.35)
		box.border_color = Color8(214, 74, 40)
		box.border_width_left = 3 if state in ["hover", "pressed", "focus"] else 0
		box.content_margin_left = 12
		button.add_theme_stylebox_override(state, box)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.grab_focus())
	return button
