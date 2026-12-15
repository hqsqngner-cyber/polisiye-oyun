## Deneme turu: oyunu kendiliğinden oynayıp ana akışı dolaşır (özellik seçimi, şehir, yüz yüze konuşma,
## arabayla gitme, büroda numara isteme, arama, harita). Bulut testinde emülatörde ekran görüntüsü almak için.
##
## Açmak için: masaüstünde `godot --path . -- --tur` (ekran görüntülerini kaydetmek için `--tur-kaydet=KLASÖR`),
## Android deneme sürümünde uygulama klasörüne "demo_tour" dosyası koymak (ci/emulator-dene.sh).
## Yayın sürümünde çalışmaz.
extends Node

const CaseSession := preload("res://scripts/core/case_session.gd")

var game
var _save_dir := ""
var _step_wait := 3.0


static func requested() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--tur" or a.begins_with("--tur-kaydet="):
			return true
	return OS.is_debug_build() and FileAccess.file_exists("user://demo_tour")


func run(g) -> void:
	game = g
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tur-kaydet="):
			_save_dir = a.trim_prefix("--tur-kaydet=")
			DirAccess.make_dir_recursive_absolute(_save_dir)
			_step_wait = 1.2
	_tour.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(name: String) -> void:
	await _wait(0.6)
	print("SON_IFADE_TUR " + name)
	if _save_dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_save_dir.path_join(name + ".png"))
	await _wait(_step_wait)


func _skip() -> void:
	var ui = game.ui
	while ui.has_dialogue():
		ui.skip_dialogue()
		await _wait(0.1)


func _def(id: String) -> Dictionary:
	return game._defs.get(id, {})


func _stand_near(character_id: String, dist := 1.6) -> void:
	var n: Node3D = game.character_node(character_id)
	if n == null:
		return
	var front: Vector3 = n.global_transform.basis.z
	var p: Vector3 = n.global_position + front * dist
	game.player.global_position = Vector3(p.x, 0.05, p.z)
	game._last_player_pos = game.player.global_position


func _tour() -> void:
	var ui = game.ui
	await _wait(2.0)
	await _shot("01-ozellik-secimi")
	ui.toggle_trait("konusturma")
	ui.toggle_trait("gozlem")
	ui.begin_case()
	await _wait(1.0)
	await _shot("02-brifing")
	await _skip()
	await _wait(1.5)
	await _shot("03-sehir-olay-yeri")

	# Fırının içinde Emre ile yüz yüze
	var s: CaseSession = game.session
	s.inspect(_def("anahtarlik"))
	game.refresh_visibility()
	_stand_near("emre")
	await _wait(0.8)
	ui.on_scene_object_tapped(_def("emre"))
	await _shot("04-emre-yuz-yuze")
	await _skip()
	ui.ask("anahtar", CaseSession.Approach.GENTLE)
	await _skip()
	ui.present("ifade_emre_anahtar", "kanit_anahtarlik")
	await _shot("05-emre-burak-adini-veriyor")
	await _skip()
	ui._set_mode(ui.Mode.EXPLORE)

	# Ekip aracıyla büroya
	ui.drive_to("buro")
	await _wait(3.0)
	await _shot("06-ekip-araci-yolda")
	await _wait(2.0)
	game.skip_drive()
	await _wait(1.0)
	await _skip()
	await _shot("07-buro-onu")

	# Büroda Leyla'dan Burak'ın numarası
	_stand_near("leyla")
	await _wait(0.5)
	ui.open_talk("leyla", false)
	await _skip()
	await _shot("08-leyla-buroda")
	ui.request_number("leyla", "burak")
	await _shot("09-numara-alindi")
	await _skip()
	ui._set_mode(ui.Mode.PHONE)
	await _shot("10-telefon-rehber")
	ui.call_person("burak")
	await _shot("11-burak-araniyor")
	await _skip()
	ui.open_map()
	await _shot("12-harita-isaret")

	# Spor salonunda Burak ile yüz yüze
	ui.drive_to("spor_salonu")
	await _wait(2.0)
	game.skip_drive()
	await _wait(0.8)
	await _skip()
	await _shot("13-spor-salonu")
	_stand_near("burak")
	await _wait(0.5)
	ui.on_scene_object_tapped(_def("burak"))
	await _skip()
	await _shot("14-burak-yuz-yuze")
	print("SON_IFADE_TUR_BITTI saat=%s kart=%d" % [s.clock_text(), s.card_ids().size()])
	if _save_dir != "":
		get_tree().quit()
