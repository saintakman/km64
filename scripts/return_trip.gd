class_name DKReturnTrip
extends Node
## İsteğe bağlı gece dönüşü: vardiyası biten memur Temra-2'den Korvan'a treni kendisi götürür. Yatağa yatarsa yol atlanır.
## Hat ters çevrilir (DKTrainDrive.turned_at): tren yine ileri gider, kilometreler geriye sayar.
## Yolda telsiz emri, boş kompartımanda bir kaçak ve hat boyunda fenerli bir kadın vardır. Sözler data/encounters.json,
## saat, prim ve kilometreler data/life.json "return" içindedir.

const STOPS_WITHIN := 45.0            ## fenerin bu kadar yakınında durulursa kapıdan binilir (m)
const HIDES_IN := DKTrainCar.COMPARTMENTS - 1      ## kaçağın kompartımanı; binenler önden yerleşir
const BY_TRACK := Vector3(4.4, DKWorldScroller.GROUND_Y, 0.0)

var running := false
var done := {}                        ## olan biten: "order", "noise", "seen", "stopped", "passed", "asked"
var lantern: DKFigure                 ## hat boyundaki kadın
var guests := {}                      ## kompartımandakiler: "stowaway", "lantern"

var _scene: Node3D
var _words: Dictionary


func setup(scene: Node3D) -> void:
	_scene = scene
	_words = scene.life.config["return"]


## Temra-2'de akşam: hat ters döner, birkaç yolcu binecek.
func begin() -> void:
	var from: String = _scene.life._last_call()
	var home: String = _scene.life.config["home"]
	_turn(_scene.data.station_km(from))
	_scene.start_return(from, home, _scene.life._seconds(_words["departs"]), int(_words["passengers"]))
	_hide_stowaway()


func _turn(at_km: float) -> void:
	running = true
	done.clear()
	_scene.drive.turned_at = at_km
	_scene.world.turn(at_km)
	_scene.world.add_guest(float(_words["lantern_km"]), _build_lantern)


func stop() -> void:
	running = false
	done.clear()
	for id in guests:
		if is_instance_valid(guests[id]):
			guests[id].queue_free()
	guests.clear()
	lantern = null
	if _scene.drive.turned_at >= 0.0:
		_scene.drive.turned_at = -1.0
		_scene.world.turn(-1.0)


func state() -> Dictionary:
	return {"running": running, "done": done.duplicate(), "aboard": guests.keys()}


func restore(saved: Dictionary) -> void:
	stop()
	if not saved.get("running", false):
		return
	_turn(_scene.data.station_km(_scene.life._last_call()))
	done = saved["done"].duplicate()
	for id in saved["aboard"]:
		if id == "stowaway":
			_hide_stowaway()
		else:
			_seat_lantern()


# --- Yoldakiler ---

func _look(role: String, model: String, dye: Color) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(model)
	var look := DKFigure.role_look(role, rng)
	look.merge({"model": model, "dye": dye}, true)
	look.erase("bag")
	return look


func _hide_stowaway() -> void:
	_seat("stowaway", _look("student", "ogrenci", Color(0.8, 0.78, 0.7)), HIDES_IN, func() -> String: return tr("%s: konuş") % tr("Kaçak yolcu"), func() -> void:
		done["noise"] = true
		if _handled():
			_scene.say(tr("Kaçak yolcu"), "Korvan'a daha var mı?")
		else:
			_scene.encounters.open("stowaway"))


func _handled() -> bool:
	return _scene.life.flags.has("stowaway_hidden") or _scene.life.flags.has("stowaway_reported")


func _seat(id: String, look: Dictionary, seat: int, prompt: Callable, talk: Callable) -> void:
	look.erase("tool")
	var figure := DKFigure.create(look, "sit", DKTrainCar.INSIDE)
	figure.transform = _scene.car.seat_transform(seat, "sit")
	add_child(figure)
	guests[id] = figure
	var box := DKInteractable.create(figure, Vector3(0, DKFigure.HIP + 0.36, 0.14), Vector3(0.5, 0.86, 0.6), prompt)
	box.collision_layer = DKInteractable.TALK_LAYER
	box.used.connect(func(_steps: int) -> void:
		if _scene.view == _scene.View.WALK:
			talk.call())


func _seat_lantern() -> void:
	_seat("lantern", _look("nurse", "hemsire", Color(1, 1, 1)), HIDES_IN - 1, func() -> String: return tr("%s: konuş") % tr("Hemşire"), func() -> void:
		_scene.say(tr("Hemşire"), "Ellerimi ısıtıyorum. Orada lazım olacaklar."))


## Fenerli kadın hattın yanında durur, tren yaklaşınca feneri sallar.
func _build_lantern(root: Node3D) -> void:
	if done.has("left") or guests.has("lantern"):
		return
	var look := _look("nurse", "hemsire", Color(1, 1, 1))
	look["tool"] = "lamp"
	lantern = DKFigure.create(look, "wave")
	lantern.position = BY_TRACK
	lantern.rotation.y = -PI * 0.5
	root.add_child(lantern)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.34)
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.position = BY_TRACK + Vector3(-0.35, 0.62, -0.24)
	root.add_child(light)
	# Uzaktan sisin içinde seçilen alev
	var flame := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	flame.mesh = ball
	flame.material_override = DKGreybox.glow(Color(1.0, 0.78, 0.42))
	flame.position = BY_TRACK + Vector3(-0.1, 0.56, -0.24)
	root.add_child(flame)
	var talk := DKInteractable.create(lantern, Vector3(0, 0.88, 0), Vector3(0.6, 1.8, 0.5), func() -> String: return tr("%s: konuş") % tr("Fenerli kadın"))
	talk.collision_layer = DKInteractable.TALK_LAYER | 1
	talk.wait = DKInteractable.TALK_WAIT
	talk.used.connect(func(_steps: int) -> void: _meet())


func _meet() -> void:
	if _scene.view == _scene.View.WALK and not _scene.life.flags.has("lantern_aboard"):
		_scene.encounters.open("lantern", "out" if _scene.life.flags.has("lantern_left") else "start")


# --- Yol ---

func _process(_delta: float) -> void:
	if not running or done.has("arrived") or _scene.life.phase != "return" or _scene.view != _scene.View.WALK:
		return
	var km: float = _scene.drive.line_km()
	var moving: bool = _scene.drive.speed_kmh > 3.0
	var flags: Dictionary = _scene.life.flags
	if not done.has("order") and km <= float(_words["order_km"]):
		done["order"] = true
		_scene.hq(_words["order"])
	if not done.has("noise") and km <= float(_words["noise_km"]):
		done["noise"] = true
		_scene.notify(_words["noise"])
	var gap: float = (km - float(_words["lantern_km"])) * _scene.drive.meters_per_km()
	if not done.has("seen") and gap < float(_words["seen_m"]):
		done["seen"] = true
		_scene.notify(_words["seen"])
	if not done.has("stopped") and not moving and absf(gap) < STOPS_WITHIN:
		done["stopped"] = true
		_scene.notify(_words["stopped"])
	if not done.has("passed") and gap < -STOPS_WITHIN - 6.0:
		done["passed"] = true
		if not done.has("stopped"):
			flags["lantern_passed"] = true
			_scene.notify(_words["passed"])
	if flags.has("lantern_aboard") and not guests.has("lantern"):
		done["left"] = true
		if is_instance_valid(lantern):
			lantern.queue_free()
		_scene.world.rebuild_places()
		_seat_lantern()
	if done.has("stopped") and not done.has("asked") and gap < -float(_words["asked_after_m"]) and moving:
		done["asked"] = true
		_scene.encounters.open("radio")


## Fenere yaklaşırken uzaklığı ve durmak isteyen için fren anı; yoksa "".
func hint(brake: float) -> String:
	if not running or not done.has("seen") or done.has("stopped") or done.has("passed"):
		return ""
	var gap: float = (_scene.drive.line_km() - float(_words["lantern_km"])) * _scene.drive.meters_per_km()
	if gap < 0.0:
		return ""
	if _scene.drive.lever != DKTrainDrive.BRAKE and gap < brake + 12.0:
		return tr("Durmak için: ŞİMDİ FREN")
	return tr("Fenere %d m") % int(gap)


## Fenerin önünde kapı açılınca kadın basamağa gelir.
func door_opened() -> void:
	if is_instance_valid(lantern) and done.has("stopped") and not done.has("passed"):
		var root: Node3D = lantern.get_parent()
		lantern.mode = "idle"
		lantern.go_to([Vector3(3.7, DKWorldScroller.GROUND_Y, DKBoarding.DOOR_Z - root.position.z)])


## Korvan'da kapı açıldı: misafirler de iner. İhbar edilen kaçağı askerler alır.
func arrive() -> void:
	done["arrived"] = true
	var delay := 2.4
	for id in guests.keys():
		var figure: DKFigure = guests[id]
		guests.erase(id)
		var look := figure.look
		figure.queue_free()
		var out := DKFigure.create(look, "idle")
		out.position = DKBoarding.STAND
		_scene.boarding.add_child(out)
		var taken: bool = id == "stowaway" and _scene.life.flags.has("stowaway_reported")
		if taken:
			_scene.say(tr("Subay"), _words["taken"])
		_scene.boarding._leave(out, delay, taken)
		delay += 1.4
	if _scene.life.flags.has("lantern_aboard"):
		_scene.say(tr("Hemşire"), _words["thanks"])
