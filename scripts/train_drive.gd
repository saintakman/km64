class_name DKTrainDrive
extends RefCounted
## MV-761'in hızı, kilometresi ve sabit hız kolu. Sahneye bağlı değildir, update() ile ilerler.
## Oyun saati gerçek zamandan hızlı akar (days_config.driving.time_scale), kilometre de saatle birlikte ilerler.
## Dışarıdaki manzara ise gerçek hızla akar: 1 oyun kilometresi = meters_per_km() metre manzara.

signal cruise_released(zone: Dictionary)  ## Kol yavaşlama bölgesi yaklaşırken kendini bıraktı

const BRAKE := 0       ## kol konumu: fren
const COAST := 1       ## kol konumu: boş
const ACCELERATION := 0.9   ## m/s²
const COASTING := 0.06
const BRAKING := 1.2

var km := 0.0
var speed_kmh := 0.0
var lever := COAST
var clock_seconds := 0.0    ## gece 22:00'den beri değil, gün başından beri saniye
var turned_at := -1.0       ## dönüş yolunda hattın ters çevrildiği kilometre; -1 ise tren kuzeye gider
var end_km := INF           ## burada zorunlu durulur
var brake_force := 1.0      ## hava basıncı ve kum: 1 tam fren
var notches: Array = []     ## kolun tuttuğu hızlar, [0] fren ve [1] boş dahil
var zones: Array = []       ## route_map.slow_zones

var _time_scale := 10.0
var _release_km := 3.0
var _released := {}


func _init(data: DKDataLoader) -> void:
	var driving: Dictionary = data.days_config["driving"]
	_time_scale = float(driving["time_scale"])
	_release_km = float(driving["cruise_release_km"])
	notches = [0, 0] + driving["lever_notches_kmh"]
	zones = data.route_map["slow_zones"]


func meters_per_km() -> float:
	return 1000.0 / _time_scale


## Hattın kilometresini trenin yoluna çevirir. Dönüşte tren yine ileri gider, kilometreler geriye sayar.
func on_track(at_km: float) -> float:
	return turned_at - at_km if turned_at >= 0.0 else at_km


## Kilometre direklerinde yazan yer.
func line_km() -> float:
	return on_track(km)


## Manzaranın kaydığı yol (metre).
func distance_m() -> float:
	return km * meters_per_km()


func speed_ms() -> float:
	return speed_kmh / 3.6


func move_lever(steps: int) -> void:
	lever = clampi(lever + steps, BRAKE, notches.size() - 1)


func lever_label() -> String:
	match lever:
		BRAKE:
			return "FREN"
		COAST:
			return "BOŞ"
	return TranslationServer.translate("%d km/s") % int(notches[lever])


func clock_text() -> String:
	var minutes := int(clock_seconds / 60.0) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## İçinde bulunulan yavaşlama bölgesi. Yoksa boş sözlük.
func current_zone() -> Dictionary:
	for zone in zones:
		if km >= float(zone["km_range"][0]) and km <= float(zone["km_range"][1]):
			return zone
	return {}


func is_speeding() -> bool:
	var zone := current_zone()
	return not zone.is_empty() and speed_kmh > float(zone["limit_kmh"]) + 3.0


## Kolun şu an verebildiği yavaşlama (m/s²).
func braking() -> float:
	return BRAKING * brake_force


func update(delta: float) -> void:
	clock_seconds += delta * _time_scale
	if km >= end_km:
		lever = BRAKE
	var speed := speed_ms()
	match lever:
		BRAKE:
			speed = move_toward(speed, 0.0, braking() * delta)
		COAST:
			speed = move_toward(speed, 0.0, COASTING * delta)
		_:
			var goal := float(notches[lever]) / 3.6
			speed = move_toward(speed, goal, (ACCELERATION if goal > speed else braking()) * delta)
	speed_kmh = speed * 3.6
	km += speed * delta / meters_per_km()
	_release_for_zones()


## Kol, sınırın üstünde bir hız tutuyorsa bölgeden önce boşa düşer. Frene oyuncu basar.
func _release_for_zones() -> void:
	for zone in zones:
		var start := float(zone["km_range"][0])
		if km < start - _release_km or km > start or _released.has(zone["id"]):
			continue
		_released[zone["id"]] = true
		if lever > COAST and float(notches[lever]) > float(zone["limit_kmh"]):
			lever = COAST
			cruise_released.emit(zone)
