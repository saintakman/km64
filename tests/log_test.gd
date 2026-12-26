extends SceneTree
## Km 64 — seyir defteri: pencereden fark etme, yazma, unutma, yırtma ve yolcunun yalanına bağlanması.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/log_test.gd

var _failures: int = 0
var scene: Node3D
var player: DKPlayerController
var book: DKLogBook


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_log"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	player = scene.player
	book = scene.log_book
	scene._leave_station()

	# Karanlık köy doğuda; koridor penceresinden görülür
	scene.jump_to(41.0)
	player.position = Vector3(0.95, 0.02, -1.95)
	player.rotation.y = PI * 0.5
	await create_timer(1.4).timeout
	_check(book.pending.is_empty(), "ters yöne bakınca not düşmüyor")
	player.rotation.y = -PI * 0.5
	await create_timer(0.5).timeout
	_check(book.pending.is_empty(), "kısa bakış yetmiyor")
	await create_timer(1.0).timeout
	_check(book.pending.size() == 1 and book.pending[0]["place"] == "Lomka", "Lomka'nın karanlığı fark edildi")
	await create_timer(1.3).timeout
	_check(book.pending.size() == 1, "aynı şey ikinci kez not olmuyor")
	_check(book.pending[0]["line"].contains("Km 41, Lomka") and book.pending[0]["line"].length() <= 68, "satır: %s" % book.pending[0]["line"])

	# Duvara bakınca görülmez, ışıklı köy kayda geçmez
	book.restart(scene.day)
	player.position = Vector3(0.95, 0.02, -2.25)
	await create_timer(1.4).timeout
	_check(book.pending.is_empty(), "duvarın arkası görülmüyor")
	scene.jump_to(57.0)
	player.position = Vector3(0.95, 0.02, -1.95)
	await create_timer(1.4).timeout
	_check(book.pending.is_empty(), "ışığı yanan köy kayda değer değil")

	# Gece: mavi fener ve makas kulübesi, giderken
	scene.set_daylight(false)
	for spot in [[38.0, "OBS_KM38_LAMP"], [64.0, "OBS_KM64_HUT_LIGHT"]]:
		scene.jump_to(spot[0])
		# İlki kapının arkasındaki pencereden, ikincisi birinci yatak vagonunun koridorundan
		player.position = Vector3(0.95, 0.02, -1.95 if spot[0] == 38.0 else 7.35)
		player.rotation.y = -PI * 0.5
		await create_timer(1.4).timeout
		_check(book.pending.any(func(n: Dictionary) -> bool: return n["id"] == spot[1]), "%s gece fark ediliyor" % spot[1])

	# Defter: açma, yazma, kapama
	scene.jump_to(41.0)
	player.position = Vector3(0.95, 0.02, -1.95)
	player.rotation.y = -PI * 0.5
	await create_timer(1.4).timeout
	var notes := book.pending.size()
	player.position = Vector3(0.87, 0.02, -7.45)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.87
	for _i in 4:
		await physics_frame
	await process_frame
	_check(player.target != null and player.target.prompt.call().contains("Yazılmamış not: %d" % notes), "defter notları gösteriyor")
	player.use(1)
	_check(scene.view == scene.View.LOG and scene.log_menu.visible, "defter açıldı")
	var index := 0
	for i in notes:
		if book.pending[i]["place"] == "Lomka":
			index = i
	scene.log_menu.click(scene.log_menu.slip_rect(index).get_center())
	_check(scene.log_menu.is_writing() and book.entries.size() == 1, "nota tıklayınca yazılmaya başlıyor")
	await create_timer(3.2).timeout
	_check(not scene.log_menu.is_writing(), "satır tamamlandı")
	scene.log_menu.close()
	_check(scene.view == scene.View.WALK, "defter kapandı")

	# Kayıt yolcunun yalanını kurar
	_check(book.dark_places() == ["Lomka"], "karanlık köy üreticiye gidiyor")
	var generator := DKPassengerGenerator.new(scene.data, 64)
	var lied := false
	for _i in 400:
		var p := generator.generate_passenger(9, "KORVAN", "SEVRAK-6", {"dark_settlements": book.dark_places()})
		lied = lied or p["claimed_origin"] == "Lomka"
	_check(lied, "Gün 8'den sonra yolcu Lomka'dan geldiğini söyleyebiliyor")

	# Yazılmayan notlar garda unutulur, yazılan kalır
	scene.stop_at("TEMRA-2")
	await process_frame
	await process_frame
	_check(book.pending.is_empty() and book.entries.size() == 1, "yazılmayan notlar garda silindi")
	book.tear_page(0)
	_check(book.entries.is_empty() and book.dark_places().is_empty(), "yırtılan sayfanın bilgisi gitti")
	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print("  %s %s" % ["[OK]  " if ok else "[HATA]", text])
	if not ok:
		_failures += 1
