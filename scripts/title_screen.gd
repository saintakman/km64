class_name DKTitleScreen
extends Control
## Oyunun açılışı: gece treni ve oyunun adı. Motorun açılış resmi (assets/title/acilis.png) bu ekranın aynısıdır, geçiş görünmez.
## Tren sahnesi arkada yüklenir, bir tuşa ya da fareye basınca başlar. Resimler tools/acilis_gorseli.gd ile oyunun içinden çekilir.

const GAME := "res://scenes/TrainTest.tscn"
const FADE_SECONDS := 0.5

var _time := 0.0
var _starting := false

@onready var _prompt: Label = $Prompt
@onready var _shade: ColorRect = $Shade


func _ready() -> void:
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	var settings := ConfigFile.new()
	if settings.load(DKPauseMenu.SETTINGS) == OK and settings.get_value("settings", "fullscreen", false):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	ResourceLoader.load_threaded_request(GAME)


func _process(delta: float) -> void:
	_time += delta
	if not _starting:
		_prompt.visible = fmod(_time, 1.4) < 1.0


func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()
	if not pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	else:
		start()


func start() -> void:
	if _starting:
		return
	_starting = true
	_prompt.visible = false
	var tween := create_tween()
	tween.tween_property(_shade, "color:a", 1.0, FADE_SECONDS)
	tween.tween_callback(func() -> void: get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(GAME)))
