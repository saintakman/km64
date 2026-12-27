extends Node3D
## Oynanabilir deneme sahnesi (F5): garda biniş, sürüş ve akan hat tek sahnede. Gün 3 gündüz seferiyle Korvan'da başlar.
## Kapı yalnızca garda açılır. Açık kapıda katlanır masa kurulur, kamera masaya kayar; sahne değişmez.

enum View { WALK, DESK, OUTSIDE, MAP, LOG, FILM, SAVE, LIFE, INSPECT }

const START_DAY := 3
const BOARDING_MINUTES := 10.0   ## kalkıştan önce garda geçen süre
const JOINT_GAP := 12.5          ## ray ek yerleri arası, metre
const DOOR_REACH := 30.0         ## peron bu kadar metre içinde durulursa kapıya denk gelir
const PLATFORM_CLEAR := 62.0     ## gara bu kadar metre kala ve geçe peron basamağın yolunu keser
const FIELD := Rect2(-45, -60, 90, 135)   ## gar dışında inince yürünebilen alan (x, z)
const MISS_KMH := 75.0           ## ileri sarınca saatin ilerleme hızı
const INSIDE_SPOT := Vector3(0.95, 0.02, -5.55)
const WAKE_YAW := PI * 0.5 + 0.3       ## yatağa ve sobaya bakar
const ARRIVAL_SPOT := Vector3(3.2, DKStationBuilder.PLATFORM + 0.02, -7.0)   ## haritadan ışınlanan oyuncunun perondaki yeri
const PLATFORM_SOUND := preload("res://assets/audio/ambience/peron.ogg")
const HALL_SOUND := preload("res://assets/audio/ambience/salon.ogg")
const NIGHT_SNOW := Color(0.6, 0.66, 0.76)
const DAY_SNOW := Color(0.72, 0.73, 0.75)
const REFUSALS := {
	"only_slip": "Karar damgası yalnızca Yol Fişine basılır.",
	"front_only": "Damga fişin ön yüzüne basılır.",
	"already_stamped": "Bu fiş zaten damgalı.",
	"not_stamped": "Önce Yol Fişini damgala.",
}
const HELP := {
	View.WALK: "WASD, Shift: koş, Ctrl: eğil · Tık: kullan · H: korna · M: harita · V: dışarı · N: gar · G: gece · Esc",
	View.DESK: "Tık: eline al · Sağ tık: çevir · K: kurallar · Boşluk: geri ver · E: kalk",
	View.MAP: "",
	View.LOG: "",
	View.FILM: "",
	View.SAVE: "",
	View.LIFE: "",
	View.INSPECT: "",
	View.OUTSIDE: "Fare: çevir · V: içeri dön · N: sonraki gar · G: gündüz/gece",
}
## Dış kameranın giremediği oylum: tren ve çevresindeki pay.
const HULL := AABB(Vector3(-2.3, -2.0, -9.9), Vector3(4.6, 5.6, 36.8))
const HELP_AFOOT := "WASD, Shift: koş, Ctrl: eğil · Tık: kullan · M: harita · N: gar · G: gece · Esc"   ## trenin dışında yürürken

var drive: DKTrainDrive
var data: DKDataLoader
var day := START_DAY
var view := View.WALK
var calls: Array = []            ## bu seferin durduğu garlar
var marks := DKRouteMarks.new()  ## haritadaki işaretler
var map := DKMapMenu.new()
var menu := DKPauseMenu.new()
var radio := DKCabRadio.new()
var panel := DKCabPanel.new()
var systems := DKTrainSystems.new()
var log_book := DKLogBook.new()
var log_menu := DKLogMenu.new()
var sidearm := DKSidearm.new()
var papers := DKDeskPapers.new()       ## kural kitapçığı
var hand := DKInspectView.new()        ## ele alınıp incelenen eşya
var bag := DKBagView.new()             ## masada açılan bavul
var atmosphere := DKAtmosphere.new()   ## sesler, izleyen adam, vurulan kapı
var messages := DKMessages.new()       ## olay yazıları ve telsiz
var ring := DKAimRing.new()            ## nişan ve çevresinde beliren halka
var questions := DKQuestionMenu.new()
var tutorial := DKTutorial.new()
var film: DKNewsreel
var life := DKLifeDay.new()        ## Gün 1: sabahtan uykuya tam bir gün
var encounters := DKEncounters.new()   ## makasçı, trene gelen kadın, yoldakiler
var trip := DKReturnTrip.new()     ## isteğe bağlı gece dönüşü
var campaign := DKCampaign.new()   ## 35 günün hikâyesi
var saves: DKSaveCard              ## yatakta açılan kayıt yuvaları

var _hall := AudioStreamPlayer.new()   ## gar salonunun uğultusu
var _orbit := Vector2(0.75, 0.16)
var _orbit_kept := _orbit
var _outside_side := 1.0      ## dış kameranın trenin hangi yanında olduğu: 1 doğu, -1 batı
var _outside_at := Vector3.ZERO
var _speech_time := 0.0
var _joint := 0.0
var _desk_blend := 0.0           ## 0 oyuncunun gözü, 1 masa başı
var _desk_view: Transform3D
var _desk_fov := 60.0
var _lean := 0.0
var _last_station := ""
var _in_town := false
var _in_tunnel := false
var _found := ""                 ## kapıdaki yolcunun bavulunda bulunan yasak eşya
var _was_kmh := 0.0
var _autosaved := ""             ## son otomatik kaydın günü ve garı
var _saved_note: Label
var _speaker: Label
var hud := DKQuietHud.new()        ## saat, gün, para, hız
var _saved_time := 0.0

@onready var car: DKTrainCar = $MV761
@onready var world: DKWorldScroller = $WorldScroller
@onready var player: DKPlayerController = $Player
@onready var desk: DKDoorDesk = $DoorDesk
@onready var boarding: DKBoarding = $Boarding
@onready var comforts: DKComforts = $Comforts
@onready var _outside_camera: Camera3D = $OutsideCamera
@onready var _prompt: Label = $Hud/Prompt
@onready var _notice: Label = $Hud/Notice
@onready var _speech: Label = $Hud/Speech
@onready var _help: Label = $Hud/Help
@onready var _hum: AudioStreamPlayer = $Hum
@onready var _clack: AudioStreamPlayer = $Clack
@onready var _crowd: AudioStreamPlayer = $Crowd
@onready var _chime: AudioStreamPlayer = $Chime


func _ready() -> void:
	data = get_node("/root/DataLoader")
	add_child(messages)
	messages.setup(self)
	drive = DKTrainDrive.new(data)
	drive.cruise_released.connect(func(zone: Dictionary) -> void:
		notify(tr("Kol bıraktı: Km %d'den sonra sınır %d km/s. Fren yap.") % [zone["km_range"][0], zone["limit_kmh"]]))
	DKFigure.watched = player
	world.dark_settlements = ["Lomka"]
	world.setup(data, drive.meters_per_km())
	world.someone_spoke.connect(say)
	car.station_here = station_here
	car.step_down_block = _step_down_block
	car.setup(drive)
	car.door_opened.connect(_on_door_opened)
	car.desk_requested.connect(open_desk)
	car.home.bed_used.connect(open_saves)
	car.home.notice.connect(notify)
	DKCurtain.walker = player
	comforts.setup(data, player, marks)
	comforts.notice.connect(notify)
	comforts.map_requested.connect(open_map)
	add_child(radio)
	radio.setup(data, Vector3(0.53, 0.9, -8.36))
	radio.rotation.y = -0.5              # koltuğa dönük, otururken uzanılır
	radio.notice.connect(notify)
	add_child(panel)
	panel.setup()
	add_child(systems)
	systems.setup(car, panel, drive)
	systems.notice.connect(notify)
	systems.spoke.connect(func(who: String, line: String) -> void:
		if who == "Merkez":
			hq(line)
		else:
			say(who, line))
	messages.clear()
	add_child(sidearm)
	sidearm.setup(player, comforts.hands)
	boarding.player = player
	sidearm.notice.connect(notify)
	add_child(log_book)
	log_book.setup(data, Vector3(1.12, 0.9, -8.03))
	log_book.noticed.connect(func(note: Dictionary) -> void: notify(tr("Not aldın: %s. Kabindeki seyir defterine yaz.") % note["note"]))
	log_book.open_requested.connect(open_log)
	add_child(log_menu)
	log_menu.setup(log_book)
	log_menu.closed.connect(_on_map_closed)
	boarding.log_book = log_book
	boarding.dark_settlements = world.dark_settlements
	add_child(map)
	map.setup(data, marks)
	map.closed.connect(_on_map_closed)
	map.travel_requested.connect(travel_to)
	add_child(menu)
	menu.setup(player)
	menu.about = _pause_words
	menu.visibility_changed.connect(func() -> void: $Hud.visible = not menu.visible)
	menu.restart_requested.connect(_restart_day)
	menu.load_requested.connect(load_slot)
	saves = DKSaveCard.create($Hud, Vector2(160, 72))
	saves.picked.connect(_save_to)
	saves.closed.connect(_on_map_closed)
	_saved_note = DKMenuStyle.words($Hud, "", Rect2(422, 342, 200, 11), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	_speaker = DKMenuStyle.words($Hud, "", Rect2(0, 0, 640, 11), 8, HORIZONTAL_ALIGNMENT_CENTER, DKMenuStyle.SOFT)
	for part in [_notice, _speech, _prompt, _help]:
		DKMenuStyle.shade(part)
	$Hud/Crosshair.visible = false
	_prompt.visible = false
	$Hud.add_child(ring)
	$Hud.add_child(hud)
	$Hud.move_child(hud, 0)
	_desk_view = desk.camera.transform
	_desk_fov = desk.camera.fov
	desk.active = false
	desk.unfolded = 0.0
	desk.action_refused.connect(func(reason: String) -> void: notify(REFUSALS[reason]))
	boarding.setup(data, desk, car)
	boarding.called.connect(func(passenger: Dictionary, line: String) -> void:
		questions.reset()
		_found = boarding.inspection.contraband_of(passenger) if passenger["bag"].get("found", false) else ""
		_list_questions()
		say(_name_of(passenger), line)
		if int(passenger.get("bribe_amount", 0)) > 0 and life.is_active():
			notify("Belgelerin arasında katlanmış para var."))
	boarding.judged.connect(func(text: String) -> void:
		_speech_time = 0.0
		notify(text))
	boarding.queue_finished.connect(func() -> void: notify("Sırada kimse kalmadı. E: masadan kalk."))
	papers.setup(data, boarding.inspection.config)
	add_child(papers)
	papers.closed.connect(func() -> void: desk.active = view == View.DESK)
	add_child(hand)
	hand.opened.connect(_on_inspect)
	hand.put_back.connect(_on_put_back)
	bag.setup(boarding.inspection.config, hand)
	add_child(bag)
	bag.closed.connect(func() -> void: desk.active = view == View.DESK)
	bag.found.connect(func(item: String) -> void:
		_found = item
		_list_questions())
	bag.asked.connect(func(item: String) -> void:
		var passenger: Dictionary = bag.passenger
		hand.reply(_name_of(passenger), boarding.inspection.ask_about(passenger, item)))
	bag.reported.connect(boarding.report)
	boarding.spoke.connect(say)
	_list_questions()
	desk.get_node("Interface").add_child(questions)
	questions.asked.connect(ask)
	desk.rule_book_requested.connect(open_rule_book)
	add_child(tutorial)
	add_child(life)
	life.setup(self)
	add_child(encounters)
	encounters.setup(self)
	add_child(trip)
	trip.setup(self)
	add_child(campaign)
	campaign.setup(self)
	boarding.story = campaign.boarders
	life.ended.connect(func() -> void: get_tree().change_scene_to_file(DKPauseMenu.TITLE))
	add_child(atmosphere)
	atmosphere.setup(self)
	atmosphere.heard.connect(say)
	atmosphere.noticed.connect(notify)
	_hum.stream = DKPlaceholderSounds.hum()
	_clack.stream = preload("res://assets/audio/train/ray.ogg")
	_crowd.stream = PLATFORM_SOUND
	_crowd.stream.loop = true
	_hall.stream = HALL_SOUND
	_hall.stream.loop = true
	_hall.volume_db = -60.0
	add_child(_hall)
	_hall.play()
	_chime.stream = DKPlaceholderSounds.chime()
	_hum.play()
	_crowd.play()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.camera.make_current()
	start_day(START_DAY)
	if DKNewsreel.requested:
		DKNewsreel.requested = false
		play_film()
	elif not DKSaveSlots.pending.is_empty():
		restore(DKSaveSlots.pending)
		DKSaveSlots.pending = {}


func _exit_tree() -> void:
	DKFigure.watched = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Günün garları, sırayla. calls akşam tek gara düşer; bu değişmez.
func day_calls() -> Array:
	var week: Dictionary = data.get_week_for_day(day)
	if week.has("calls"):
		return week["calls"]
	for service in data.route_map["weekly_service"]:
		if int(service["week"]) == int(week["week"]):
			return service["calls"]
	return calls


## Seferi ilk garda, kalkıştan önce, tren dururken başlatır.
func start_day(new_day: int) -> void:
	day = new_day
	DKShopRooms.stock_day = day
	calls = day_calls()
	boarding.clear()
	boarding.crowd = -1
	trip.stop()
	campaign.clear_day()
	encounters.reset()
	atmosphere.reset()
	desk.present_passenger({})
	var departure: PackedStringArray = str(DKDaylight.timetable(data, day)["dep"]).split(":")
	drive.clock_seconds = (int(departure[0]) * 60 + int(departure[1]) - BOARDING_MINUTES) * 60.0
	radio.day = day
	world.set_day(day)
	world.hut_lit = day % 2 == 1
	set_daylight(DKDaylight.is_day_service(data.days_config, day))
	stop_at(str(calls[0]))
	if day == int(life.config["day"]):
		life.begin()
	elif life.carried:
		life.wake()
	else:
		life.stop()
	life.carried = false
	if life.is_active():
		campaign.begin_day()
		life.morning = {"life": life.state(), "campaign": campaign.state()}


## Gece bitti: ertesi günün sabahı, oyuncu yatağının yanında.
func begin_next_day() -> void:
	life.carried = true
	start_day(day + 1)
	encounters.stop()
	view = View.WALK
	$Hud.visible = true
	messages.clear()
	_speech_time = 0.0
	player.stand_up()
	player.camera.make_current()
	player.rotation.y = WAKE_YAW
	player.camera.rotation.x = -0.1
	player.position = INSIDE_SPOT
	player.settle()
	_enable_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	notify(tr("Gün %d · %s · %s") % [day, DKCampaignCalendar.date_for_day(data.days_config, day), calls[0]])
	campaign.morning()


## Vardiya başladı: kapı açıksa sıra hemen kurulur.
func begin_boarding() -> void:
	campaign.arrive(station_here())
	if car.is_door_open():
		_on_door_opened()


## Yeni oyun: açılış filmi, ardından Gün 1.
func play_film() -> void:
	view = View.FILM
	_enable_player(false)
	$Hud.visible = false
	film = DKNewsreel.new()
	add_child(film)
	film.finished.connect(begin_new_game)
	film.play(self)


## Gün 1: sabah, oyuncu yatağının yanında, tren Korvan'da kalkışı bekliyor.
func begin_new_game() -> void:
	start_day(int(life.config["day"]))
	view = View.WALK
	$Hud.visible = true
	messages.clear()
	_speech_time = 0.0
	player.stand_up()
	player.camera.make_current()
	player.rotation.y = WAKE_YAW
	player.camera.rotation.x = -0.1
	player.position = INSIDE_SPOT
	player.settle()
	_enable_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	tutorial.start(self)


## Vardiya bitti: tren boş olarak ilk gara dönmüştür, akşamdır ve kimse binmez.
func begin_evening(code: String, seconds: float) -> void:
	trip.stop()
	calls = [code]
	boarding.clear()
	boarding.crowd = -1
	set_daylight(false)
	drive.clock_seconds = seconds
	stop_at(code)
	player.stand_up()
	player.position = INSIDE_SPOT
	player.settle()


## Gece dönüşü: tren yönünü değiştirmiş, son garda birkaç yolcu bekler.
func start_return(from: String, to: String, seconds: float, passengers: int) -> void:
	calls = [from, to]
	boarding.clear()
	boarding.crowd = passengers
	set_daylight(false)
	drive.clock_seconds = seconds
	stop_at(from)
	player.stand_up()
	player.position = INSIDE_SPOT
	player.settle()


## Yaşam gününün kâğıtlarından biri açılırken ve kapanırken.
func enter_life() -> void:
	view = View.LIFE
	_enable_player(false)


func leave_life() -> void:
	_on_map_closed()


func set_daylight(value: bool) -> void:
	($Snow/Line.material_override as ShaderMaterial).set_shader_parameter("night", not value)
	if get_node_or_null("Sky") == null:
		var sky := DKSkyDome.new()
		sky.name = "Sky"
		add_child(sky)
		add_child(DKLampShadows.new())
	DKDaylight.apply(value, $Environment.environment, $Sun)
	world.set_snow_color(DAY_SNOW if value else NIGHT_SNOW)
	world.rebuild_places()


## Treni garın durma noktasına, durur hâlde koyar.
func stop_at(code: String) -> void:
	_leave_station()
	drive.speed_kmh = 0.0
	drive.lever = DKTrainDrive.BRAKE
	jump_to(_track_km(code))


func jump_to(km: float) -> void:
	drive.km = km
	world.set_travelled(drive.distance_m())


## Oyunun anlattığı olay: italik, daktiloyla yazılır.
func notify(text: String) -> void:
	messages.tell(text)
	_show_notice(text, true)


## Merkez'den ya da başka bir yerden telsizle gelen söz.
func hq(line: String, who := "") -> void:
	messages.radio(line, who)


func say(who: String, line: String) -> void:
	_speaker.text = who
	_speaker.add_theme_color_override("font_color", DKMenuStyle.SOFT)
	_speech.text = line
	_speech_time = maxf(6.0, line.length() * 0.075)


## Olay yazısı italik ve harf harf, sürüş uyarısı düzdür.
func _show_notice(text: String, told: bool) -> void:
	_notice.text = text
	_notice.add_theme_font_override("font", DKType.ITALIC if told else DKType.TEXT)
	_notice.visible_characters = messages.letters() if told else -1


## Tren bir garda duruyorsa kodu, yoksa "".
func station_here() -> String:
	if drive.speed_kmh > 0.5:
		return ""
	for code in calls:
		if absf(_track_km(code) - drive.km) * drive.meters_per_km() <= DOOR_REACH:
			return code
	return ""


## Gar dışında aşağı inmeyi engelleyen neden, yoksa "".
func _step_down_block() -> String:
	if drive.lever != DKTrainDrive.BRAKE:
		return "Önce kolu frene al"
	match world.no_footing():
		"viaduct":
			return "Viyadükte inilmez"
		"tunnel":
			return "Tünelde inilmez"
	for station in data.route_map["stations"]:
		if absf(drive.on_track(float(station["km"])) - drive.km) * drive.meters_per_km() < PLATFORM_CLEAR:
			return "Kapı peronun ucuna denk geliyor"
	return ""


## Garın trenin yolundaki yeri; dönüş seferinde hat ters akar.
func _track_km(code: String) -> float:
	return drive.on_track(data.station_km(code))


func next_call() -> String:
	for code in calls:
		if _track_km(code) > drive.km + DOOR_REACH / drive.meters_per_km():
			return code
	return ""


func _process(delta: float) -> void:
	# Son garda fren kendiliğinden basar
	var end := str(calls.back())
	drive.end_km = minf(_track_km(end), campaign.hold_km()) - _brake_distance() / drive.meters_per_km()
	if life.phase == "free":
		drive.end_km = drive.km        # vardiya başlamadan kalkılmaz
	if view != View.LIFE:              # kâğıt okunurken dünya bekler
		drive.update(delta)
	world.set_travelled(drive.distance_m())
	if view == View.FILM:
		_hum.volume_db = -80.0
		_crowd.volume_db = -80.0
		_update_snow()
		return
	questions.aside = not desk.held.is_empty() or desk.stamp_in_hand != ""
	questions.shown = view == View.DESK and desk.has_documents() and papers.showing == "" and not bag.is_open()
	player.sway = clampf(drive.speed_kmh / 80.0, 0.0, 1.0)
	var pull := (drive.speed_kmh - _was_kmh) / 3.6 / maxf(delta, 0.001)
	_was_kmh = drive.speed_kmh
	DKCurtain.pull = clampf(pull, -2.0, 2.0)
	player.push = lerpf(player.push, clampf(pull, -2.0, 2.0), 1.0 - exp(-3.0 * delta))
	_track_station()
	_update_sound(delta)
	_update_snow()
	_update_outside_camera()
	_update_desk_camera(delta)
	map.show_position(drive.line_km(), calls, drive.clock_text())
	comforts.show_position(drive.line_km(), calls)
	comforts.hands.visible = view == View.WALK
	if view == View.WALK:
		log_book.watch(delta, player.camera, world, {"day": day, "km": drive.line_km(), "speed": drive.speed_kmh, "clock": drive.clock_text(), "is_day": DKDaylight.is_day})
	_update_hud(delta)
	if player.position.y < -4.0:
		player.position = INSIDE_SPOT
		player.settle()
	if car.field:
		_keep_near_train()


## Gar dışında inen oyuncu trenden fazla uzaklaşamaz.
func _keep_near_train() -> void:
	var at := Vector2(player.position.x, player.position.z)
	var kept := at.clamp(FIELD.position, FIELD.end)
	if at != kept:
		player.position.x = kept.x
		player.position.z = kept.y
		notify("Daha uzağa gitme, treni gözden kaybedersin.")


func _brake_distance() -> float:
	return drive.speed_ms() * drive.speed_ms() / (2.0 * drive.braking())


func _track_station() -> void:
	var here := station_here()
	if here != "" and here != _last_station:
		_last_station = here
		var station := world.station(here)
		boarding.station = station
		_chime.play()
		atmosphere.arrive()
		campaign.arrive(here)
		encounters.arrive(here)
		var lines: Array = station.announcements() if station != null else []
		if not lines.is_empty():
			say("Hoparlör", lines[0])
		var lost := log_book.forget()
		notify(tr("%s garı. Biniş kapısı kabinin hemen arkasında.") % here if lost == 0 else tr("%s garı. Deftere yazmadığın not unutuldu: %d") % [here, lost])
		_autosave()
	elif drive.speed_kmh > 2.0 and (car.field or (here == "" and _last_station != "")):
		_leave_station()
	for code in calls:
		var station := world.station(code)
		if station != null:
			station.clock_seconds = drive.clock_seconds


func _leave_station() -> void:
	if view == View.DESK:
		_finish_desk()
	car.close_door()
	car.set_field(false)
	world.set_walkable(false)
	comforts.leave_outside()
	atmosphere.leave_station()
	encounters.leave()
	campaign.leave_platform()
	boarding.depart()
	_last_station = ""
	if is_afoot():
		player.position = INSIDE_SPOT
		player.settle()


## Oyuncu trenin dışında: peronda, gar salonunda ya da karda.
func is_afoot() -> bool:
	return player.position.x > DKTrainCar.HALF - 0.05 or player.position.y < -0.2


func _on_door_opened() -> void:
	if car.field:
		world.set_walkable(true)
		notify("Basamaktan karın üstüne inebilirsin.")
		trip.door_opened()
		campaign.door_opened()
		return
	world.set_walkable(false)
	var here := station_here()
	if life.phase == "evening":
		notify("Akşam kimse binmiyor. Kapı senin için açık.")
		return
	if life.phase == "free":
		notify("Yolcular daha gelmedi. Kapı senin için açık.")
		return
	if life.phase == "night":
		notify("Gar boş. Vardiya bitti.")
		return
	boarding.station = world.station(here)
	var left := boarding.open_doors(here, day, calls.slice(calls.find(here) + 1))
	if trip.running and here == str(calls.back()):
		trip.arrive()
	if left > 0:
		notify(tr("%d yolcu indi.") % left)
	elif not boarding.waiting.is_empty():
		notify(tr("%d yolcu sıraya giriyor. Masayı aç.") % boarding.waiting.size())


## Menüden: aynı günü ilk gardan, kalkıştan önce yeniden başlatır.
func _restart_day() -> void:
	if view == View.DESK:
		_finish_desk()
	elif view == View.OUTSIDE:
		set_outside(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.stand_up()
	log_book.restart(day)
	sidearm.reset()
	tutorial.stop()
	var dawn := life.morning.duplicate(true)
	start_day(day)
	if day != int(life.config["day"]) and not dawn.is_empty():
		life.restore(dawn["life"])
		campaign.restore(dawn["campaign"])
		drive.clock_seconds = life.starts_at() - 40.0 * 60.0 if life.phase == "shift" else life._seconds(life.config["free_from"])
		life.morning = dawn
	player.position = INSIDE_SPOT
	player.settle()
	notify(tr("Gün %d baştan başladı.") % day)


# --- Kayıt ---

## Oyunun o anki hâli. Masada kaydedilemez; tren yolda da olsa hızıyla birlikte yazılır.
func state() -> Dictionary:
	return {
		"day": day, "place": _last_station, "clock": drive.clock_text(), "is_day": DKDaylight.is_day,
		"km": drive.km, "speed": drive.speed_kmh, "lever": drive.lever, "seconds": drive.clock_seconds, "calls": calls,
		"player": INSIDE_SPOT if is_afoot() else player.position, "yaw": player.rotation.y, "pitch": player.camera.rotation.x,
		"in_chair": player.seated and not comforts.on_toilet,
		"boarding": boarding.state(), "comforts": comforts.state(), "log": log_book.state(), "marks": marks.items,
		"systems": systems.state(), "rounds": sidearm.rounds, "shells": [sidearm.boxed, sidearm.spare], "radio": radio.current, "tutorial": tutorial.index, "life": life.state(), "atmosphere": atmosphere.state(), "trip": trip.state(), "campaign": campaign.state(), "morning": life.morning}


func restore(saved: Dictionary) -> void:
	start_day(saved["day"])
	calls = saved.get("calls", calls)
	if DKDaylight.is_day != saved["is_day"]:
		set_daylight(saved["is_day"])
	drive.speed_kmh = saved["speed"]
	drive.lever = saved["lever"]
	drive.clock_seconds = saved["seconds"]
	life.restore(saved.get("life", {}))
	campaign.restore(saved.get("campaign", {}))
	life.morning = saved.get("morning", {})
	trip.restore(saved.get("trip", {}))
	atmosphere.restore(saved.get("atmosphere", {}))
	jump_to(saved["km"])
	_last_station = saved["place"]
	_autosaved = "%d/%s" % [day, _last_station]
	boarding.restore(saved["boarding"])
	comforts.restore(saved["comforts"])
	log_book.restore(saved["log"])
	marks.items = saved["marks"]
	marks.changed.emit()
	if saved.has("systems"):
		systems.restore(saved["systems"])
	sidearm.rounds = saved["rounds"]
	var shells: Array = saved.get("shells", [DKSidearm.BOXED, 0])      # eski kayıtta yoktur
	sidearm.restock(int(shells[0]), int(shells[1]))
	if saved["radio"] >= 0:
		radio.tune(saved["radio"])
	# v0.05 kayıtlarında vagon dardı: oyuncu güvenli bir yere konur
	player.position = saved["player"] if saved.has("life") else INSIDE_SPOT
	player.settle()
	player.rotation.y = saved["yaw"]
	player.camera.rotation.x = saved["pitch"]
	if saved["in_chair"]:
		comforts.sit_down()
	if saved["tutorial"] >= 0:
		tutorial.start(self, saved["tutorial"])
	notify("Kayıt yüklendi.")


## Tren yeni bir gara girince bir kez kaydeder.
func _autosave() -> void:
	var stop := "%d/%s" % [day, _last_station]
	if stop == _autosaved:
		return
	_autosaved = stop
	_show_saved("Otomatik kayıt yapıldı" if DKSaveSlots.write(DKSaveSlots.AUTO, state()) else "Kayıt yazılamadı")


## Yatak: Gün 1 akşamı uyku da sorulur.
func open_saves() -> void:
	if view == View.WALK and not life.ask_bed():
		show_saves()


## Oyuncu bir yuva seçer.
func show_saves() -> void:
	view = View.SAVE
	_enable_player(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	saves.open(true)


func _save_to(slot: String) -> void:
	_show_saved("Oyun kaydedildi" if DKSaveSlots.write(slot, state()) else "Kayıt yazılamadı")
	saves.close()


func _show_saved(text: String) -> void:
	_saved_note.text = text
	_saved_time = 4.0


## Esc menüsünden: sahne baştan açılır ve kayıt kurulur.
func load_slot(slot: String) -> void:
	DKSaveSlots.pending = DKSaveSlots.read(slot)
	if not DKSaveSlots.pending.is_empty():
		get_tree().change_scene_to_file(DKTitleScreen.GAME)


# --- Harita ---

func open_map() -> void:
	if view != View.WALK:
		return
	view = View.MAP
	_enable_player(false)
	map.open()


## Haritada tıklanan gara ışınlar: tren o garda durur, kapı açılır, oyuncu perondadır. Saat ilerlemez.
## Gar bu seferin durağı değilse durak olur. Otomatik kayıt yazılmaz, bakmaya gelen ilerlemesini kaybetmez.
func travel_to(code: String) -> void:
	map.close()
	if life.phase in ["evening", "night", "free"]:
		notify("Tren bu gece burada. Garlara vardiyada gidilir.")
		return
	if trip.running:
		notify("Dönüş seferindesin. Yol Korvan'a.")
		return
	if station_here() == code:
		notify("Zaten bu gardasın.")
		return
	if not calls.has(code):
		calls = calls.duplicate()
		calls.append(code)
		calls.sort_custom(func(a: String, b: String) -> bool: return _track_km(a) < _track_km(b))
	player.stand_up()
	_autosaved = "%d/%s" % [day, code]
	stop_at(code)
	player.position = ARRIVAL_SPOT if car.open_door() else INSIDE_SPOT
	player.velocity = Vector3.ZERO
	player.settle()
	player.rotation.y = -PI * 0.5
	player.camera.rotation.x = 0.0


func open_log() -> void:
	if view != View.WALK:
		return
	view = View.LOG
	_enable_player(false)
	log_menu.open(tr("Gün %d · %s") % [day, DKCampaignCalendar.date_for_day(data.days_config, day)])


func _on_map_closed() -> void:
	view = View.WALK
	_enable_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Masa ---

func open_desk() -> void:
	if view != View.WALK:
		return
	if player.position.x > DKTrainCar.HALF - 0.1:
		notify("Masa vagonun içinden açılır.")
		return
	view = View.DESK
	_enable_player(false)
	_lean = 0.0
	desk.camera.global_transform = player.camera.global_transform
	desk.camera.fov = player.camera.fov
	desk.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_desk_blend", 1.0, 0.75).set_trans(Tween.TRANS_SINE)
	tween.tween_property(desk, "unfolded", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		if view == View.DESK:
			desk.active = true
			boarding.open_desk())


func close_desk() -> void:
	if view != View.DESK or not desk.active:
		return
	if not boarding.can_close():
		notify("Önce kapıdaki yolcunun belgelerini geri ver.")
		return
	desk.active = false
	messages.clear()
	boarding.close_desk()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_desk_blend", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(desk, "unfolded", 0.0, 0.5).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(func() -> void:
		if view == View.DESK:
			_finish_desk())


## Yasak eşya bir kez bulununca bavul kapalıyken de sorulabilir ve ihbar edilebilir.
func _list_questions() -> void:
	var list: Array = boarding.inspection.config["questions"].duplicate()
	if _found != "":
		list.append_array([{"id": "contraband", "text": "Bu eşya ne?"}, {"id": "report", "text": "Askerlere haber ver"}])
	var passenger: Dictionary = boarding.current.get("passenger", {})
	if life.is_active() and day > 1 and not passenger.is_empty():
		if int(passenger.get("bribe_amount", 0)) > 0 and not passenger.get("bribed", false):
			list.append({"id": "bribe", "text": tr("Parayı cebine koy · %d R") % int(passenger["bribe_amount"])})
		if passenger.get("travel_slip", {}).get("back_symbol") != null and passenger.get("dialogue", {}).has("ask_back_symbol"):
			list.append({"id": "symbol", "text": "Fişin arkasındaki işaret ne?"})
		if _found == "" and passenger.get("outcomes", {}).has("report"):
			list.append({"id": "report", "text": "Askerlere haber ver"})
		if campaign.owned.has("UPG_LEDGER_INDEX"):
			list.append({"id": "ledger", "text": "Fihriste bak"})
		if campaign.owned.has("UPG_RADIO_VERIFY"):
			list.append({"id": "centre", "text": "Merkez'e sor"})
	questions.questions = list


func _on_inspect() -> void:
	if view != View.WALK:
		return
	view = View.INSPECT
	_enable_player(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_put_back() -> void:
	if view == View.INSPECT:
		_on_map_closed()


## Kapıdaki yolcuya soru. "Bavulu açın" sorusu, yolcu izin verirse bavulu açar.
func ask(question: String) -> void:
	if boarding.current.is_empty() or not desk.has_documents():
		return
	var passenger: Dictionary = boarding.current["passenger"]
	match question:
		"contraband":
			say(_name_of(passenger), boarding.inspection.ask_about(passenger, _found))
			return
		"report":
			boarding.report(_found)
			return
		"bribe":
			campaign.take_bribe(passenger)
			notify("Para cebinde. Karar hâlâ senin, ama artık bedeli var.")
			_list_questions()
			return
		"symbol":
			say(_name_of(passenger), passenger["dialogue"]["ask_back_symbol"])
			return
		"ledger":
			notify(campaign.look_up(passenger))
			return
		"centre":
			campaign.ask_centre(passenger)
			return
	say(_name_of(passenger), boarding.inspection.answer(passenger, question))
	if question == "open_bag" and boarding.inspection.can_search(passenger):
		desk.active = false
		bag.open(passenger)


func open_rule_book() -> void:
	if view == View.DESK and desk.active:
		desk.active = false
		papers.open_book(day)


func _finish_desk() -> void:
	papers.close()
	bag.close()
	desk.active = false
	desk.unfolded = 0.0
	desk.take_stamp("")
	_desk_blend = 0.0
	boarding.close_desk()
	desk.present_passenger({})
	view = View.WALK
	player.camera.make_current()
	_enable_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Kamera oyuncunun gözünden masa başına kayar. Elde belge yokken fare yukarı gidince baş da kalkar, peron görünür.
func _update_desk_camera(delta: float) -> void:
	if view != View.DESK:
		return
	var up := 0.0
	if desk.active and desk.held.is_empty() and desk.stamp_in_hand == "":
		var height := get_viewport().get_visible_rect().size.y
		up = 1.0 - smoothstep(0.0, 0.24, get_viewport().get_mouse_position().y / height)
	_lean = lerpf(_lean, up, 1.0 - exp(-5.0 * delta))
	var goal := desk.global_transform * _desk_view * Transform3D(Basis(Vector3.RIGHT, 0.42 * _lean), Vector3.ZERO)
	desk.camera.global_transform = player.camera.global_transform.interpolate_with(goal, _desk_blend)
	desk.camera.fov = lerpf(player.camera.fov, _desk_fov, _desk_blend)


func _enable_player(value: bool) -> void:
	player.target = null
	player.velocity = Vector3.ZERO
	player.set_physics_process(value)
	player.set_process_unhandled_input(value)


# --- Girdi ---

func _unhandled_input(event: InputEvent) -> void:
	if view in [View.FILM, View.LIFE, View.INSPECT]:
		return
	if view == View.SAVE:
		if event.is_action_pressed("ui_cancel"):
			saves.close()
		return
	if view == View.OUTSIDE:
		_outside_input(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				menu.open()
			KEY_E:
				close_desk()
			KEY_H:
				if view in [View.WALK, View.OUTSIDE] and not is_afoot():
					systems.sound_horn()
			KEY_TAB:
				hud.open = not hud.open
			KEY_M:
				open_map()
			KEY_K:
				open_rule_book()
			KEY_T:
				tutorial.toggle()
			KEY_ENTER, KEY_KP_ENTER:
				tutorial.skip()
			KEY_BACKSPACE:
				tutorial.skip_all()
			KEY_DOWN, KEY_PAGEDOWN:
				tutorial.scroll(1)
			KEY_UP, KEY_PAGEUP:
				tutorial.scroll(-1)
			KEY_Q:
				if view == View.WALK:
					comforts.throw_cigarette()
			KEY_V:
				if view == View.OUTSIDE:
					set_outside(false)
				elif view == View.WALK and is_afoot():
					notify("Trene dışarıdan yalnızca içindeyken bakabilirsin.")
				elif view == View.WALK:
					set_outside(true)
			KEY_R:
				if view == View.WALK:
					sidearm.reload()
			KEY_N:
				_jump_next()
			KEY_G:
				if view != View.DESK:
					set_daylight(not DKDaylight.is_day)
					notify("Gri gündüz." if DKDaylight.is_day else "Gece.")


func _outside_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_orbit.x -= event.relative.x * 0.004
		_orbit.y = clampf(_orbit.y + event.relative.y * 0.003, -0.02, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			drive.move_lever(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			drive.move_lever(-1)


func set_outside(value: bool) -> void:
	view = View.OUTSIDE if value else View.WALK
	_enable_player(not value)
	(_outside_camera if value else player.camera).make_current()


## Sonraki garda durur. Son gardaysa ertesi günün seferi başlar.
func _jump_next() -> void:
	if view == View.DESK:
		notify("Önce masadan kalk.")
		return
	var next := next_call()
	if life.phase in ["evening", "night", "done"]:
		notify("Günü bitirmek için yatağına yat.")
		return
	if life.phase == "free":
		life.start_shift()
		return
	if campaign.is_held():
		notify("Makas çevrilmeden gidilmez. Kapıyı aç, in, kolu çevir.")
		return
	if next == "" and life.is_active():
		life.finish_shift()
		return
	if next == "":
		start_day(day % int(data.days_config["meta"]["total_days"]) + 1)
		notify(tr("Gün %d · %s seferi · %s") % [day, tr("gündüz") if DKDaylight.is_day else tr("gece"), calls[0]])
		return
	var stop: float = campaign.must_stop_before(_track_km(next))
	if stop < INF:
		drive.clock_seconds += (stop - drive.km) / MISS_KMH * 3600.0
		_leave_station()
		drive.speed_kmh = 0.0
		drive.lever = DKTrainDrive.BRAKE
		jump_to(stop)
		return
	drive.clock_seconds += (_track_km(next) - drive.km) / MISS_KMH * 3600.0
	stop_at(next)


# --- Görüntü ve ses ---

func _update_hud(delta: float) -> void:
	var playing := view in [View.WALK, View.DESK, View.OUTSIDE]
	if playing:
		_speech_time -= delta
	if _speech_time <= 0.0 and (view != View.DESK or not desk.has_documents()):
		_speech.text = ""
	messages.refresh(delta, playing, _speech_time > 0.0)
	var hint := _driving_hint()
	_show_notice(hint if hint != "" else messages.told, hint == "")
	ring.visible = view == View.WALK
	ring.aim(tr(player.target.prompt.call()) if player.target != null and view == View.WALK else "")
	_help.text = HELP[view] if papers.showing == "" and not bag.is_open() else ""
	if view == View.WALK and is_afoot():
		_help.text = HELP_AFOOT
	_help.visible = hud.open or view in [View.DESK, View.OUTSIDE]
	_saved_time -= delta
	if _saved_time <= 0.0:
		_saved_note.text = ""
	_place_words()
	hud.visible = view in [View.WALK, View.DESK, View.OUTSIDE]
	hud.refresh(delta, _hud_state())


## Konuşma yürürken altta, masada yolcunun göğsündedir; belge ele alınınca yukarı çekilir. Uyarı masada sol altta, belge eldeyken yukarıda durur.
func _place_words() -> void:
	var at_desk := view == View.DESK
	var held := at_desk and not desk.held.is_empty()
	var top := 288.0
	if at_desk:
		top = 4.0 if held else 122.0
	var playing := view in [View.WALK, View.DESK, View.OUTSIDE]
	_speech.visible = playing and _speech.text != "" and not (held and _notice.text != "")
	_speaker.visible = _speech.visible
	_notice.visible = playing
	_saved_note.visible = playing
	_saved_note.position.y = 296.0 if hud.open else 342.0     # Tab açıkken tuş satırına yer kalır
	_speaker.position.y = top
	_speech.position = Vector2(160 if at_desk else 100, top + 10.0)
	_speech.size = Vector2(320 if at_desk else 440, 28)
	_notice.position = Vector2(170, 6) if held else Vector2(18, 288) if at_desk else Vector2(100, 324)
	_notice.size = Vector2(265, 32) if held else Vector2(150, 46) if at_desk else Vector2(440, 22)
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_TOP if held else VERTICAL_ALIGNMENT_BOTTOM
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if at_desk and not held else HORIZONTAL_ALIGNMENT_CENTER


## Esc menüsünün solundaki satırlar.
func _pause_words() -> Dictionary:
	var place := _last_station if _last_station != "" else tr("Km %d") % roundi(maxf(drive.line_km(), 0.0))
	var to := next_call()
	if to != "" and to != _last_station and drive.speed_kmh > 1.0:
		place += " · %s, %.1f km" % [to, maxf(_track_km(to) - drive.km, 0.0)]
	var record := DKSaveSlots.read(DKSaveSlots.latest())
	return {"clock": drive.clock_text(), "day": "%s, %s" % [tr("Gün %d") % day, DKCampaignCalendar.date_for_day(data.days_config, day)],
		"place": place, "saved": tr("Son kayıt %s") % record["clock"] if not record.is_empty() else ""}


func _hud_state() -> Dictionary:
	var parts: Array = [tr("Gün %d") % day, DKCampaignCalendar.date_for_day(data.days_config, day), _last_station if _last_station != "" else tr("Km %d") % roundi(maxf(drive.line_km(), 0.0))]
	if view == View.DESK:
		parts.append(tr("Sırada %d") % boarding.waiting.size())
	var state := {"clock": drive.clock_text(), "rest": ", ".join(parts), "money": life.money() if life.is_active() else -1,
		"goal": tr(life.goal()) if life.is_active() and view != View.DESK else "", "drive": view != View.DESK and drive.speed_kmh > 1.0}
	if state["drive"]:
		var zone := drive.current_zone()
		var to := next_call()
		var from := ""
		for code in calls:
			if code != to and _track_km(code) <= drive.km + DOOR_REACH / drive.meters_per_km():
				from = code
		var start := _track_km(from) if from != "" else 0.0
		var end := _track_km(to) if to != "" else drive.km
		state.merge({"speed": roundi(drive.speed_kmh), "lever": tr("Kol: %s") % tr(drive.lever_label()), "from": from,
			"limit": tr("sınır %d km/s") % int(zone["limit_kmh"]) if not zone.is_empty() else "",
			"to": "%s, %.1f km" % [to, maxf(end - drive.km, 0.0)] if to != "" else "", "part": clampf(inverse_lerp(start, end, drive.km), 0.0, 1.0) if end > start else 0.0})
	return state


## Gara yaklaşırken frene ne zaman basılacağını söyler.
func _driving_hint() -> String:
	if drive.is_speeding():
		return "Makas bölgesinde sınırı aşıyorsun."
	var lantern := trip.hint(_brake_distance()) + campaign.hint(_brake_distance())
	if lantern != "" and messages.told_time <= 2.0:
		return lantern
	var next := next_call()
	if next == "" or drive.speed_kmh < 1.0:
		return ""
	var left := (_track_km(next) - drive.km) * drive.meters_per_km()
	if left > 420.0:
		return ""
	if drive.lever != DKTrainDrive.BRAKE and left < _brake_distance() + drive.speed_ms() * 0.7 + 6.0:
		return tr("%s: ŞİMDİ FREN") % next
	return tr("%s garına %d m") % [next, int(left)]


func _name_of(passenger: Dictionary) -> String:
	return DKBoarding.name_of(passenger)


var _snow_drift := Vector3.ZERO


func _update_snow() -> void:
	# Duran trende kar savrulmaz, süzülür. Garın kendi karı varsa hattınki yağmaz
	_snow_drift += Vector3(-0.5, -1.05, maxf(drive.speed_ms(), 0.0) * 0.55 + 0.35) * get_process_delta_time()
	var falling: ShaderMaterial = $Snow/Line.material_override
	falling.set_shader_parameter("drift", _snow_drift)
	falling.set_shader_parameter("streak", drive.speed_kmh * 0.0011)
	var station := world.station(_last_station) if _last_station != "" else null
	var bored := world.in_tunnel()
	if bored != _in_tunnel:
		_in_tunnel = bored
		$Snow.visible = not bored
		var look: Dictionary = DKDaylight.LOOKS["day" if DKDaylight.is_day else "night"]
		get_world_3d().environment.ambient_light_energy = look["energy"] * (0.35 if bored else 1.0)
	$Snow/Line.visible = station == null or not station.has_snowfall()


func _update_outside_camera() -> void:
	var center := Vector3(0, 0.6, -2.0)
	var offset := Vector3(sin(_orbit.x) * cos(_orbit.y), sin(_orbit.y), cos(_orbit.x) * cos(_orbit.y)) * 13.0
	if _last_station != "":
		# Garda kamera binaya ve yandaki vagonlara girmesin
		offset.x = clampf(offset.x, -5.2, 7.6)
	if world.in_tunnel():
		offset = Vector3(clampf(offset.x, -2.4, 2.4), clampf(offset.y, 0.0, 3.6), offset.z)
	var at := center + offset
	at.y = maxf(at.y, DKWorldScroller.GROUND_Y + (2.4 if _last_station != "" and offset.x > 0.0 else 0.5))
	at = _keep_outside(at)
	_outside_camera.position = at
	_outside_camera.look_at(center)


## Dış kamera trenin içine giremez: yan duvara ya da çatıya dayanır. Öteki yana çatının üstünden veya burnun önünden geçilir.
func _keep_outside(at: Vector3) -> Vector3:
	var along := at.z > HULL.position.z and at.z < HULL.end.z
	if along and at.y < HULL.end.y:
		if _outside_at.y >= HULL.end.y and absf(at.x) < HULL.end.x:
			at.y = HULL.end.y                                 # çatıdan iniyor
		elif at.x * _outside_side < HULL.end.x:
			if at.x * _outside_side < 0.0:
				_orbit.x = _orbit_kept.x                      # duvara dayandı, öteki yana sıçramaz
			at.x = _outside_side * HULL.end.x
	if not along or at.y >= HULL.end.y or at.x * _outside_side >= HULL.end.x:
		_outside_side = signf(at.x) if at.x != 0.0 else _outside_side
	_orbit_kept = _orbit
	_outside_at = at
	return at


func _update_sound(delta: float) -> void:
	var ratio := clampf(drive.speed_kmh / 80.0, 0.0, 1.0)
	_hum.pitch_scale = 0.7 + ratio * 0.7
	_hum.volume_db = lerpf(-24.0, -13.0, ratio) + (5.0 if _in_tunnel else 0.0)
	# Gar uğultusu kapı kapalıyken boğuk, açıkken ve peronda gürdür
	var loud := -60.0
	if _last_station != "":
		loud = -11.0 if car.is_door_open() or view == View.OUTSIDE else -25.0
	var station := world.station(_last_station) if _last_station != "" else null
	var in_hall := station != null and station.is_in_hall(player.global_position)
	var in_town := station != null and view != View.OUTSIDE and station.is_in_town(player.global_position)
	if in_hall or in_town:
		loud = -30.0 if in_hall or station.is_in_shop(player.global_position) else -17.0
	if in_town and not _in_town:
		notify(station.town_name())
	_in_town = in_town
	_crowd.volume_db = move_toward(_crowd.volume_db, loud, delta * 45.0)
	_hall.volume_db = move_toward(_hall.volume_db, -14.0 if in_hall else -60.0, delta * 45.0)
	_joint += drive.speed_ms() * delta
	if _joint >= JOINT_GAP:
		_joint = fmod(_joint, JOINT_GAP)
		_clack.volume_db = lerpf(-22.0, -10.0, ratio)
		_clack.pitch_scale = randf_range(0.94, 1.06)
		_clack.play()
		player.jolt(0.05 * ratio)
