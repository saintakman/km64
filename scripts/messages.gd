class_name DKMessages
extends Node
## Oyunun iki ses tonu. Telsizden gelen söz (radio): mandal, cızırtılı ses ve düz yazı; peş peşe gelenler sıraya girer.
## Oyunun kendisinin anlattığı olay (tell): keçeli daktiloyla harf harf yazılan italik yazı.

const SOUNDS := "res://assets/audio/train/"
const LETTERS_PER_SECOND := 42.0
const LETTERS_PER_KEY := 3             ## her harfte değil, üç harfte bir tuş duyulur
const RADIO_COLOR := Color(1.0, 0.83, 0.52)

var told := ""                         ## ekrandaki olay yazısı
var told_time := 0.0
var _waiting: Array = []               ## sıradaki telsiz sözleri: [kim, söz]
var _letters := 0.0
var _keys: Array[AudioStream] = []
var _voices: Array[AudioStream] = []
var _key := AudioStreamPlayer.new()
var _bell := AudioStreamPlayer.new()
var _radio := AudioStreamPlayer.new()
var _scene: Node3D
var _turn := 0


func setup(scene: Node3D) -> void:
	_scene = scene
	for i in 4:
		_keys.append(load(SOUNDS + "daktilo%d.ogg" % (i + 1)))
	for i in 3:
		_voices.append(load(SOUNDS + "telsiz%d.ogg" % (i + 1)))
	_bell.stream = load(SOUNDS + "daktilo_can.ogg")
	_bell.volume_db = -30.0
	_key.max_polyphony = 3
	_radio.volume_db = -13.0
	for player in [_key, _bell, _radio]:
		add_child(player)


## Olay yazısı.
func tell(text: String) -> void:
	if text == told and told_time > 0.0:
		told_time = _reading(text)
		return
	told = text
	told_time = _reading(text)
	_letters = 0.0


func clear() -> void:
	told = ""
	told_time = 0.0
	_waiting.clear()


## Telsizden söz. who boşsa Merkez konuşur.
func radio(line: String, who := "") -> void:
	_waiting.append([who if who != "" else tr("Telsiz · Merkez"), line])


func is_quiet() -> bool:
	return _waiting.is_empty()


static func _reading(text: String) -> float:
	return maxf(6.0, text.length() * 0.085)


## shown: yazılar şu an görünüyor mu; kart ya da harita açıkken süre işlemez. busy: başka biri konuşuyor.
func refresh(delta: float, shown: bool, busy: bool) -> void:
	if not shown:
		return
	if told_time > 0.0:
		told_time -= delta
		var length := tr(told).length()
		var before := int(_letters)
		_letters = minf(_letters + delta * LETTERS_PER_SECOND, length)
		if int(_letters) / LETTERS_PER_KEY != before / LETTERS_PER_KEY:
			_key.stream = _keys.pick_random()
			_key.pitch_scale = randf_range(0.95, 1.05)
			_key.volume_db = randf_range(-31.0, -27.0)
			_key.play()
		if int(_letters) == length and before < length:
			_bell.play()
		if told_time <= 0.0:
			told = ""
	if not busy and not _waiting.is_empty():
		var next: Array = _waiting.pop_front()
		_radio.stream = _voices[_turn % _voices.size()] if next[1].length() > 60 else _voices[0]
		_turn += 1
		_radio.play()
		_scene.say(next[0], next[1])
		_scene._speaker.add_theme_color_override("font_color", RADIO_COLOR)


func letters() -> int:
	return int(_letters)
