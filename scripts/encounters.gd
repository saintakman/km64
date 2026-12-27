class_name DKEncounters
extends Node
## Seçimli karşılaşmalar: makasçı ve önceki makinistin defteri, trene gelen kadın, gece seferindeki kaçak ve fenerli kadın.
## Sözler ve sonuçlar data/encounters.json içindedir; kartı DKLifeDay gösterir.

signal finished(id: String, choice: Dictionary)   ## kart kapandı; choice son seçim

const DATA := "res://data/encounters.json"
const LODGE := "lodge"                ## makasçının oturduğu lojman (towns.json)
const HUSTLER_SPOT := Vector3(5.1, DKStationBuilder.PLATFORM, -3.0)
const CALLS_AT := 4.6                 ## bu kadar yaklaşınca seslenir (m)
const WAITS_FOR := 22.0               ## oyuncu bu kadar uzaklaşınca gider (m)
const NIGHTS := 3                     ## öteki gecelerde üç gardan birinde görünür

var config: Dictionary
var scene_id := ""                    ## açık karşılaşma
var hustler: DKFigure

var _scene: Node3D
var _step := {}
var _pending := {}                    ## kararan ekranın ardından uygulanacak seçim
var _hello := false
var _lodge: DKShop                    ## sözü bağlanmış lojman


func setup(scene: Node3D) -> void:
	_scene = scene
	config = JSON.parse_string(FileAccess.get_file_as_string(DATA))


func reset() -> void:
	stop()
	_pending = {}
	leave()


# --- Konuşma ---

func is_open() -> bool:
	return scene_id != ""


## step: "start" ya da sahnenin başka bir adımı. Adımda "body" satırları koşullu olabilir: {"text", "if", ...}.
func open(id: String, step := "start") -> void:
	scene_id = id
	_step = config[id][step]
	var buttons: Array = []
	for i in _step["choices"].size():
		var choice: Dictionary = _step["choices"][i]
		if _fits(choice):
			buttons.append({"id": "choice%d" % i, "text": choice["text"], "off": int(choice.get("cost", 0)) > _scene.life.money()})
	var body: Array = []
	for line in _step["body"]:
		if line is String:
			body.append(line)
		elif _scene.campaign.fits(line):
			body.append(line["text"])
	var card := {"title": _step["title"], "body": body, "buttons": buttons, "closable": false}
	if _step.has("sub"):
		card["sub"] = _step["sub"]
	if _step.get("paper", false):
		card["paper"] = true
	elif _step["choices"].any(func(c: Dictionary) -> bool: return c.has("cost") and _fits(c)):
		card["sub"] = tr("Cebinde %d R") % _scene.life.money()
	_scene.life.show_card(card)


func _fits(choice: Dictionary) -> bool:
	if choice.get("paid", false) and not _scene.life.is_active():
		return false
	return _scene.campaign.fits(choice)


func choose(button: String) -> void:
	var choice: Dictionary = _step["choices"][int(button.trim_prefix("choice"))]
	if choice.get("fade", false):
		_pending = choice
		_scene.life.darken(func() -> void: _apply(_pending))
		return
	_apply(choice)


func _apply(choice: Dictionary) -> void:
	var life: DKLifeDay = _scene.life
	life.apply(choice)
	var id := scene_id
	if choice.has("to"):
		open(id, choice["to"])
		return
	stop()
	life.close_card()
	if id == "hustler":
		leave()
	finished.emit(id, choice)


func stop() -> void:
	scene_id = ""
	_step = {}


# --- Makasçı ---

## Kapı vurulana kadar lojmanda kimse yoktur. Sonra lamba yanar, izler oraya gider.
func _lodge_life() -> void:
	if _scene.life.phase != "evening" or _scene.life.town != _scene.life.config["home"]:
		return
	var station: DKStation = _scene.world.station(_scene.life.config["home"])
	if station == null:
		return
	var lodge := station.shop(LODGE)
	if lodge == null:
		return
	var home: bool = _scene.atmosphere.knock_step >= 2
	if lodge.locked == home:
		lodge.locked = not home
		if home:
			_leave_tea(station)
	if home and lodge.furnished and _lodge != lodge:
		_lodge = lodge
		var man := lodge.person("switchman")
		if man != null:
			_talk_with(man, func() -> void: open("switchman", "again" if _scene.life.flags.has("notebook") else "start"))


## Aynı adam: lojmandaysa çay evinde oturmaz.
func _leave_tea(station: DKStation) -> void:
	var tea := station.shop("tea")
	var man := tea.person("makasci") if tea != null else null
	if man != null:
		tea.people.erase(man)
		station.people.erase(man)
		man.queue_free()


## Kişinin sıradan sözünün yerine karşılaşma açılır.
func _talk_with(figure: DKFigure, start: Callable) -> void:
	var talk: DKInteractable = figure.get_node("Talk")
	for link in talk.used.get_connections():
		talk.used.disconnect(link["callable"])
	talk.used.connect(func(steps: int) -> void:
		if steps > 0 and _scene.view == _scene.View.WALK:
			start.call())


# --- Trene gelen kadın ---

## Akşam Korvan'da hep, öteki gecelerde arada bir: peronda bekler, yaklaşınca seslenir.
func arrive(code: String) -> void:
	leave()
	if DKDaylight.is_day or _scene.life.flags.has("hustler_met"):
		return
	if _scene.life.is_active() and not _scene.life.phase in ["free", "evening"] or not _scene.campaign._visit.is_empty():
		return
	if (not _scene.life.is_active() or _scene.day > int(_scene.life.config["day"])) and posmod(hash("%s/%d" % [code, _scene.day]), NIGHTS) != 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var look := DKFigure.role_look("hostess", rng)
	look.merge({"model": "genc_kadin", "dye": Color(1.5, 0.55, 0.62)}, true)
	hustler = DKFigure.create(look, "lean")
	hustler.position = HUSTLER_SPOT
	hustler.rotation.y = -PI * 0.5
	add_child(hustler)
	_hello = false
	var talk := DKInteractable.create(hustler, Vector3(0, 0.88, 0), Vector3(0.5, 1.75, 0.42), func() -> String: return tr("%s: konuş") % "Lena")
	talk.name = "Talk"
	talk.collision_layer = DKInteractable.TALK_LAYER | 1
	talk.wait = DKInteractable.TALK_WAIT
	talk.used.connect(func(steps: int) -> void:
		if steps > 0 and _scene.view == _scene.View.WALK:
			_scene.life.flags["hustler_met"] = true
			open("hustler", "again" if _scene.life.flags.has("lena") or _scene.life.flags.has("lena_tea") else "start"))


## Kadın gara döner; gar yoksa silinir.
func leave() -> void:
	if not is_instance_valid(hustler):
		hustler = null
		return
	var gone := hustler
	hustler = null
	gone.mode = "idle"
	gone.get_node("Talk").queue_free()
	if _scene.boarding.station != null and is_instance_valid(_scene.boarding.station) and _scene.drive.speed_kmh < 0.5:
		_scene.boarding.station.errands.see_off(gone)
	else:
		gone.queue_free()


func _process(_delta: float) -> void:
	_lodge_life()
	if not is_instance_valid(hustler) or _scene.view != _scene.View.WALK:
		return
	var away: float = _scene.player.global_position.distance_to(hustler.global_position)
	if away < CALLS_AT and not _hello and _scene.car.is_door_open():
		_hello = true
		hustler.mode = "idle"
		var to: Vector3 = _scene.player.global_position - hustler.global_position
		hustler.face(atan2(to.x, to.z))
		_scene.say("Lena", "Memur bey! Soban yanıyor mu? Benimki söndü.")
	elif away > WAITS_FOR:
		leave()
